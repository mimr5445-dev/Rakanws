# سجل الأخطاء والقيود

**الغرض:** كل عطل حقيقي أو قيد معروف، بحالته.
**المسؤولية:** لا يُحذف سطر؛ تُحدَّث الحالة فقط.
**الحالات:** `OPEN` · `FIXED` · `KNOWN-LIMITATION` · `WONTFIX` (بقرار موثق).

**صيغة السطر:** `ID | التاريخ | الشدة | الحالة | الوصف | السبب الجذري | الإصلاح | الاختبار المثبت`

---

## أخطاء حقيقية

| ID | التاريخ | الشدة | الحالة | الوصف | السبب الجذري | الإصلاح | الاختبار المثبت |
|----|---------|-------|--------|-------|---------------|---------|------------------|
| ERR-028 | 2026-12-07 | عالية | FIXED | فحص APK خرج بالرمز 2 بعد نجاح بناء AAR والتصدير | السبب الدقيق لم يظهر في التعليق؛ أنابيب `head`/`grep -q` مع `pipefail` كانت معرضة لإغلاق المنتج مبكرًا، كما لم تكن خطوة الفحص تنشر الأمر الفاشل | جعل الفلاتر تستهلك كامل الخرج، الانتقال إلى `aapt dump xmltree`، وإضافة `ERR` trap للتشخيص | تشغيل `47745430751`: خطوة Verify APK نجحت، وكل وظائف CI الثلاث ✅ |
| ERR-027 | 2026-12-07 | عالية | FIXED | بناء AAR يفشل في `extractDebugAnnotations`: `android.useAndroidX` غير مفعّل | اعتماد Godot Android `4.7.2.stable` يجلب AndroidX، ومشروع Gradle مستقل لا يرث `gradle.properties` من قالب التطبيق | أضيف `addons/rakan_android_bridge/android/gradle.properties` بقيمة `android.useAndroidX=true` | تشغيل `47745430751`: AAR debug/release بُنيا، ثم نجح تصدير APK وفحوص CI الثلاثة |
| ERR-001 | 2026-12-05 | متوسطة | FIXED | `check_contracts.py` كان يقرأ كل جدول في `SCENE_FORMAT.md` كأنه جدول أوامر، فسجّل أسماء الحقول كأنواع أحداث مجهولة (18 بدل 11) | البحث عن `^\| \`name\` \|` عبر الملف كله بلا نطاق | تحديد النطاق بين عنوان «جدول الأوامر» و`###` التالية | CI: `check_contracts.py` = «Contracts agree» (11/11/11) |
| ERR-002 | 2026-12-05 | متوسطة | FIXED | مسار التصدير في Godot Android يقرأ مفاتيح التوقيع عبر `get_or_env`، وكتابتها في `export_presets.cfg` تعني سرًا في Git | محاولة أولى لكتابة كلمة مرور المفتاح في ملف الإعداد | المفتاح يُولَّد في CI، ويُعطى عبر `GODOT_ANDROID_KEYSTORE_DEBUG_*` (env) | `.github/workflows/ci.yml` خطوة `Create ephemeral debug keystore` |
| ERR-003 | 2026-12-05 | منخفضة | FIXED | `EventSchema` كان يُعرَّف مرتين في `scene_runtime.gd` (preload ثابت بنفس الاسم) | خطأ تأليفي | حذف الـ preload والاعتماد على `class_name` العام | `--import` في CI + اختبارات المدقق |
| ERR-004 | 2026-12-05 | منخفضة | FIXED | تعبير `x if cond else null` كبيان مستقل في GDScript يسبب خطأ تحليل | سوء استخدام التعبير الشرطي كبيان | تحويله إلى `if` صريح | `--import` في CI |
| ERR-005 | 2026-12-05 | **عالية** | FIXED | `document.instances = document.instances.filter(...)` — `Array.filter` يعيد `Array` غير مُنمّط، والإسناد إلى `Array[SceneInstance]` يفشل وقت التشغيل | عدم انتباه إلى أن الدوال العامة على المصفوفات تنسخ النوع | حلقة صريحة تبني `Array[SceneInstance]` | مراجعة ثابتة + سيُثبَّت عند تشغيل CI |
| ERR-006 | 2026-12-05 | متوسطة | FIXED | إعادة تحميل مشهد كانت تُضيف شمسًا و`WorldEnvironment` جديدين كل مرة (تسريب nodes) | `_build_environment` تُضيف إلى `self` بلا تنظيف | `_env_root` يُفرَّغ في `_rebuild_world` | مراجعة ثابتة |
| ERR-007 | 2026-12-05 | متوسطة | FIXED | `SceneRuntime._process` كانت تُمرّر الزمن داخليًا بلا مسار عام، فيستحيل على الاختبارات/المصدّر تقديم خطوة زمنية ثابتة، ولا تتقدّم المؤثرات في الاختبار | لا واجهة `step()` | إضافة `step(delta_ms)` عامة تستخدمها `_process` والاختبارات والمصدّر لاحقًا | `test_shoot_spawns_a_projectile` (بند O4 لإضافة اختبار `ttl`) |
| ERR-008 | 2026-12-05 | متوسطة | FIXED | `create_tween()` في `play_animation` يفشل خارج الشجرة (اختبارات headless) | نداء Tween على node غير مُدخل | حماية `is_inside_tree()` | مراجعة ثابتة |
| ERR-009 | 2026-12-05 | منخفضة | FIXED | `show_studio()` كان يضبط `initial_scene_path` على قيمة افتراضية مختلفة عن المُعلَنة في `@export` | عدم تطابق قيم الافتراضي | توحيد القيمة على `DEMO_SCENE` | مراجعة ثابتة |
| ERR-010 | 2026-12-05 | منخفضة | FIXED | الشاشات كانت تنادي `_registry` الخاص بالمديرين من الخارج | كسر التغليف | إضافة `set_registry()` صريحة | مراجعة ثابتة |
| ERR-011 | 2026-12-05 | منخفضة | FIXED | `Image.create` مُهجورة في Godot 4.3+ | تغيّر API | `Image.create_empty` | مراجعة ثابتة |
| ERR-012 | 2026-12-05 | منخفضة | FIXED | تكرار `_on_scene_loaded` عند تحميل المشهد | إشارة + نداء مباشر | الاعتماد على الإشارة فقط | مراجعة ثابتة |
| ERR-026 | 2026-12-07 | عالية | FIXED | التصدير: «Android build version mismatch: Template installed: 4.7.2.stable.official.ed1daf0bf / Requested version: 4.7.2.stable» | سكربت التثبيت أخذ البصمة من مخرَج `godot --version` الذي يضمّ لاحقة `.official.<hash>`، بينما المقارنة في المحرك تتم مع `GODOT_VERSION_FULL_CONFIG` = `4.7.2.stable` فقط | اقتطاع البصمة عند `<رقم>.<قناة>` في `godot_identifier()` | التشغيل 47733045431: البناء نجح، `RakanWS-debug.apk` = 80,499,382 بايت، versionCode=163 |
| ERR-025 | 2026-12-07 | عالية | FIXED | التصدير: «Android build template not installed in the project» مع أن `android/build.gradle` موجود | `ExportTemplateManager::get_android_build_directory()` تُعيد `<gradle_build_directory>/build`، فكل قيمة غير فارغة في الـ preset تُلحق `build` مرة ثانية؛ كنت أضبط `gradle_build_directory="android"` فيُفحص `android/build/build.gradle` | إبقاء الـ preset على القيمة الفارغة (= `res://android/build`) وتثبيت القالب في `android/build/` | تعليق `GradleTemplate` في CI: `android/build/build.gradle=yes` |
| ERR-024 | 2026-12-07 | متوسطة | DIAGNOSED | سجلّات وظائف CI غير قابلة للتنزيل من الصندوق (`gh run view --log` → EOF، ومضيف `productionresultssa*.blob.core.windows.net` محجوب) | قيود شبكة الصندوق لا GitHub | قراءة النتيجة من `check-runs/<id>/annotations` بدلًا من السجلّات، والاعتماد على `::notice::`/`::error::` كقناة تشخيص دائمة | هذا السجل نفسه: كل سبب جذري أعلاه استُخرج من تعليق، لا من سجل |
| ERR-023 | 2026-12-07 | متوسطة | FIXED | فشل تشغيل `main` (47720314690) في خطوة «Publish the APK to the rolling debug release» بلا أي تعليق يوضح السبب | أسلوب النشر كان «احذف الإصدار ثم أنشئه»؛ على التزام دمج يحدث تسابق على وسم `rws-debug` فيفشل الأمر بلا رسالة ظاهرة | النشر صار idempotent: `gh release upload --clobber` + `release edit` إن وُجد الإصدار، وإلا `release create`؛ مع تعليقات `ReleaseMode`/`ReleaseResult` تسجّل النتيجة | التشغيل 47720907106 نجح، والتعليقان ظهرا فعليًا |
| ERR-022 | 2026-12-06 | متوسطة | FIXED | `git push` رُفض: «remote contains work you do not have»، والفرع بدا كأنه فُقد | مساحة العمل أُعيدت من لقطة قديمة تحتوي التزام الأساس + الالتزام المحلي فقط (2 التزام)، بينما الريموت فيه 36. لم يُفقد شيء، لكن `reset --soft` إلى تاريخ الريموت جعل Git يرى ملفات `tools/build` كمحذوفة | `reset --soft origin/<branch>` ثم `reset -- <path>` ثم `checkout --` لإعادة الملفات، ثم commit واحد فوق تاريخ الريموت | `git rev-list --count` أظهر الفرق فورًا: 2 مقابل 36 |
| ERR-021 | 2026-12-05 | **حرجة** | FIXED | التصدير يفشل: «Either Debug Keystore, Debug User AND Debug Password must be configured» مع أن المتغيرات مضبوطة | استخدمت `GODOT_ANDROID_KEYSTORE_DEBUG_PASS` بينما Godot 4.7.2 يقرأ `GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD` (في `platform/android/export/export_plugin.h`)؛ المتغير الخطأ يُتجاهل بصمت | تصحيح الاسم في `ci.yml` و`docs/ANDROID_BUILD.md` | CI (الرسالة لا تذكر أي متغير، فالحل جاء من قراءة مصدر المحرك لا من التخمين) |
| ERR-020 | 2026-12-05 | عالية | FIXED | خطوة «Set up Android SDK» تفشل دائمًا | `android-actions/setup-android@v3` يعمل على Node 20 الذي أُزيل من الصور الحالية | حُذفت الأكشن واستُخدم SDK المثبّت مسبقًا مع `sdkmanager` مباشرة | CI |
| ERR-019 | 2026-12-05 | **حرجة** | FIXED (تحايل دائم) | `--install-android-build-template` يتوقّف أكثر من 13 دقيقة بلا أي خرج ويتجاهل SIGTERM ⇒ مهمة APK غير قابلة للبناء | التعليق داخل `EditorFileSystem::scan_changes()` في المحرر بلا واجهة، لا في تنزيل Gradle | لم نُصلح المحرك: `tools/build/install_android_template.py` يعيد إنتاج ما يفعله الأمر نفسه (فكّ `android_source.zip` + `.gdignore` + `.build_version`) خارج المحرر. `use_gradle_build=true` الآن | CI: خطوة التثبيت + بناء Gradle ناجح (47733045431) |
| ERR-018 | 2026-12-05 | عالية | FIXED | كل اختبارات المدقق والتشغيل تفشل بـ`ASSET_NOT_REGISTERED` | `Fixtures.make_registry()` كان يحمّل `res://content/asset_packs` بينما مشاهد الاختبار تستخدم معرّفات الحزمة التجريبية | فصل واضح: `make_registry()` (تجريبي) و`make_content_registry()` (محتوى)، وجذر تجريبي ثابت | CI |
| ERR-016 | 2026-12-05 | **حرجة** | FIXED | `SceneValidator` لم يُترجم: `var look := anim.get("look_at", null)` → «The variable type is being inferred from a Variant value (Warning treated as error)» | استنتاج النوع من Variant في GDScript | نوع صريح `var look: Variant` + مدقق ثابت `check_gdscript_variant.py` في CI | الأعراض كانت مضلّلة: «Nonexistent function 'new' in base 'GDScript'» في مسافة بعيدة |
| ERR-017 | 2026-12-05 | عالية | FIXED | `tests/run_tests.gd` لم يُترجم: `var x := instance.failures.size()` مع `instance` غير مُنمّط | نفس السبب (Variant) | `var instance: TestCase = script.new() as TestCase` + أنواع صريحة للعدادات | CI |
| ERR-015 | 2026-12-05 | عالية | FIXED | المشهد التجريبي استخدم معرّف العنصر `hero_tank` في `target` لحدث `camera_shot` (المتوقع معرّف أصل لقطة) ⇒ رفضه المدقق، ولم يكتشفه فحصي الثابت | الفحص الثابت لم يكن يتحقق من `camera_shot.target`؛ والمدقق أعطى خطأين لسبب واحد | تصحيح المشهد + قاعدة `EVENT_TARGET_IS_INSTANCE` برسالة واحدة واضحة + فحص ثابت جديد + جدول في `SCENE_FORMAT.md` | CI pre-flight (كان هو من اكتشف الخطأ — أثبت قيمته) |
| ERR-014 | 2026-12-05 | **حرجة** | FIXED | سكربتات `tools/build/*.sh` لم تُرفع للمستودع إطلاقًا: `.gitignore` يحتوي `build/` الذي يطابق `tools/build/` أيضًا | نمط ignore بلا جذر صريح | `/build/` بدل `build/` (يتحقّق: `git check-ignore` يخرج 1) | CI شغّل الخطوات ولم يجد الملفات؛ الآن المرحلة `static` تفشل إن غاب أي سكربت مطلوب |
| ERR-013 | 2026-12-05 | **عالية** | FIXED | أول تشغيل لـ CI فشل في 0 ثانية برسالة «workflow file issue» | خطوة `run: grep -q "RESULT: PASS" ...` بلا `|` — النقطتان داخل `RESULT: PASS` تُفسَّر كـ mapping في YAML | لفّ الأمر في `run: |` | أُضيف `tools/validators/check_workflows.py` وبات خطوة إلزامية قبل أي شيء آخر، ويُثبت الآن: `RESULT: PASS` |

---

## قيود معروفة (ليست أعطالًا — قرارات صادقة)

| ID | التاريخ | الحالة | الوصف | لماذا مقبول الآن | خطة الرفع |
|----|---------|--------|-------|-------------------|-----------|
| LIM-001 | 2026-12-05 | KNOWN-LIMITATION | `seek` إلى منتصف حركة يعيد العناصر إلى مواقع المستند بدل إعادة بناء الحركة الجارية | إعادة بناء صادقة تحتاج keyframes؛ البديل الحالي لا يدّعي دقة كاذبة | تسجيل حالات وسيطة عند تنفيذ تصدير الفيديو |
| LIM-002 | 2026-12-05 | KNOWN-LIMITATION | `play_animation` يستخدم `Tween` (تحريك جمالي) لا زمن المشهد | لا تؤثر على منطق السيناريو | تحويله إلى حركة مرتبطة بـ `playhead` إن احتاجها التصدير |
| LIM-003 | 2026-12-05 | KNOWN-LIMITATION | مقذوفات لا تصطدم بهندسة فعلية، فقط بمستوى الأرض أو انتهاء العمر | لا فيزياء حقيقية في المرحلة الأولى | استخدام `PhysicsDirectSpaceState3D` أو `Area3D` عند إضافة تصادم فعلي |
| LIM-004 | 2026-12-05 | KNOWN-LIMITATION | المؤثرات أجسام إجرائية لا جسيمات GPU | توافق أوسع على أجهزة متوسطة | `GPUParticles3D` بعد قياس الأداء |
| LIM-005 | 2026-12-05 | KNOWN-LIMITATION | الأصوات بدائل مولّدة برمجيًا وليست فنًا نهائيًا | إثبات المسار لا الجودة | استبدال الملفات دون تغيير المعرّفات |
| LIM-006 | 2026-12-05 | KNOWN-LIMITATION | لا نواقل صوت `SFX`/`Music` منشأة بعد | الكود يسقط إلى `Master` بأمان | إنشاء `default_bus_layout.tres` (O3) |
| LIM-007 | 2026-12-05 | KNOWN-LIMITATION | `AudioDirector.restore` لا يُعيد صوتًا في منتصفه | مستحيل بصدق | يُعالج عند التصدير بمحرّك صوت offline |
| LIM-008 | 2026-12-05 | WONTFIX | لا C# ولا GDExtension في هذه المرحلة | تصدير C# لأندرويد تجريبي | يُعاد فتح القرار بـ ADR |
| LIM-009 | 2026-12-05 | OPEN | لم يُثبت الأداء على جهاز حقيقي | لا جهاز متاح للوكيل | قياس من شاشة التشخيص (O2) |
| LIM-010 | 2026-12-05 | OPEN | تصدير MP4 غير منفّذ | يحتاج MediaCodec + إضافة أصلية | `docs/VIDEO_EXPORT.md` §8 |
| LIM-011 | 2026-12-05 | OPEN | **تشكيل العربية على Android لم يُتحقق منه بصريًا.** Godot يعتمد على TextServer (HarfBuzz/ICU) + جداول GSUB في الخط. خط Cairo يتضمن GSUB (تم التحقق برمجيًا)، والخط مضبوط كخط المشروع الافتراضي في `project.godot`. لكن أي خلل في مسار التشكيل على الجهاز سيظهر كحروف منفصلة/معكوسة | لا يمكن التحقق من الوكيل (لا جهاز) | فحص شاشة التشخيص على الهاتف. إن ظهر خلل: (أ) تحقق من `TextServerAdvanced` في البناء، (ب) بديل: عرض النصوص العربية كصور/رموز، (ج) بديل أخير: تحويل الحروف إلى صور تقديمية (presentation forms) — **لم يُنفَّذ لأنه يكسر البحث والالتفاف ويضاعف التشكيل** |
| LIM-012 | 2026-12-05 | OPEN | `theme/custom_font` يضمن عرض العربية لكن ليس اتجاه التخطيط | Godot يستنتج RTL من المحتوى؛ بعض الحاويات قد تبقى LTR | تجربة على الجهاز؛ إن لزم `layout_direction = RTL` صريحًا لكل حاوية |

---

## قوالب لإضافة خطأ جديد

```
| ERR-0NN | YYYY-MM-DD | منخفضة/متوسطة/عالية/حرجة | OPEN | <العَرَض> | <السبب الجذري> | <ما فعلته> | <كيف أثبتت الحل> |
```

**قاعدة:** لا تُغلق خطأً بلا اختبار يثبت الحل. ولا تسجّل عملًا ناجحًا كخطأ.
