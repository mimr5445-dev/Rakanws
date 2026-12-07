# بناء Android — من المصدر إلى APK على الهاتف

**الغرض:** الطريقة الوحيدة الموثوقة للحصول على APK بدون حاسب.
**المصدر:** `.github/workflows/ci.yml` + `tools/build/*.sh` + حقائق Godot 4.7.2 من المصدر الرسمي.
**المسؤولية:** أي تعديل لمسار البناء يجب أن يمرر هذا الملف معه.

---

## 1. المتطلبات المثبتة (Godot 4.7.2)

مستخرجة من `platform/android/java/app/config.gradle` في وسم 4.7.2-stable:

| المكوّن | الإصدار | ملاحظات |
|---------|---------|---------|
| JDK | 17 | إلزامي لـ AGP 8.6.1 |
| Android Gradle Plugin | 8.6.1 | يوفّره قالب Godot |
| Gradle | 8.11.1 | wrapper داخل القالب |
| compileSdk | 36 | يجب تثبيت `platforms;android-36` |
| build-tools | 36.1.0 | يجب تثبيت `build-tools;36.1.0` |
| NDK | 29.0.14206865 | يحتاجه قالب Gradle |
| minSdk | 24 | أدنى إصدار مدعوم في هذا المشروع |
| targetSdk | 36 | |
| ABI | arm64-v8a فقط | أخفّ APK؛ استبعاد 32-bit/x86 |

الحزم: `platform-tools`, `platforms;android-36`, `build-tools;36.1.0`, `cmake;3.22.1`, `ndk;29.0.14206865`.

---

## 2. البناء السحابي (المسار المعتمد للمستخدم)

### رابط مباشر (بلا تسجيل دخول) — الأسرع من الهاتف

```
https://github.com/mimr5445-dev/Rakanws/releases/download/rws-debug/RakanWS-debug.apk
```

كل بناء ناجح يستبدل هذا الملف في إصدار `rws-debug` (‏prerelease متجدد).
هذا رابط ثابت لا يتغير، يُفتح مباشرة على الهاتف ويبدأ التنزيل.
`versionCode` يزيد تلقائيًا مع رقم التشغيل (`100 + GITHUB_RUN_NUMBER`) كي
يقبل أندرويد التثبيت فوق النسخة السابقة.

### كيف أحصل على APK؟
1. افتح تبويب **Actions** في مستودع `Rakan-war01`.
2. اختر آخر تشغيل لـ **CI** على `main` (أو شغّله يدويًا من `workflow_dispatch`).
3. من قسم **Artifacts** نزّل **`RakanWS-debug-apk`**.
4. فكّ الـ zip على الهاتف، اضغط ملف `RakanWS-debug.apk` لتصديقه.
5. إن منع أندرويد التثبيت: **الإعدادات → التطبيقات → التثبيت من مصادر غير معروفة** للمتصفح/مدير الملفات.
6. مع `BUILD_INFO.txt` ستحصل على: الالتزام، الإصدار، بصمة SHA-256، حجم الملف، وقت البناء.

### مراحل الـ workflow

| المرحلة | ما تفعله | تفشل عند |
|---------|----------|-----------|
| `static` | فحص JSON، مراجع الأصول، تطابق العقود، فهرس التوثيق | JSON مكسور، أصل مفقود، انحراف في الصيغة/de؛ بدون تحميل Godot (ثوانٍ) |
| `godot-tests` | تحميل Godot 4.7.2، `--import`، تشغيل `tests/run_tests.gd` | خطأ سكربت، اختبار فاشل |
| `android-apk` | قوالب، JDK 17، Android SDK، keystore مؤقت، تثبيت قالب Gradle، تصدير | غياب APK، غياب `libgodot_android.so` |

**التحقق أن التطبيق ليس «WebView مغلّف»:** يُفحص أن APK يحتوي `lib/arm64-v8a/libgodot_android.so`
و`assets/_cl_*` (حزمة المشروع المصدّرة).

---

## 2.1 مسار التصدير المعتمد الآن (بناء Gradle كامل)

**القرار:** يُصدَّر APK ببناء Gradle (`gradle_build/use_gradle_build=true`).
هذا هو المسار الذي يجعل المشاركة (Share) ممكنة: `FileProvider` يحتاج `AndroidManifest.xml`
حقيقيًا داخل مشروع Gradle، ولا يمكن حقنه بقالب جاهز.

### كيف يُثبَّت القالب دون المحرر

الأمر `godot --headless --install-android-build-template` **لا يُستخدم**: يتوقّف في
`EditorFileSystem::scan_changes()` ويتجاهل SIGTERM (ERR-019).

بدلًا منه، الخطوة `Install the Android Gradle build template` تشغّل:

```bash
python3 tools/build/install_android_template.py
```

والسكربت يعيد إنتاج ما يفعله `ExportTemplateManager::install_android_template_from_file`
حرفيًا، بلا تشغيل المحرر:

1. يفكّ `android_source.zip` من مجلد قوالب التصدير إلى `android/build/`
2. يكتب `android/build/.gdignore` (فارغ) كي لا يمسح Godot الشجرة
3. يكتب `android/.build_version` = **بصمة القالب**
4. ينشئ `android/local.properties` بـ`sdk.dir` حتى يعمل `gradlew` بلا بيئة سطح مكتب

### ثلاث نقاط تُفشل التصدير بصمت — محفوظة هنا كي لا تتكرر

| النقطة | القيمة الصحيحة | الخطأ إن خالفتها |
|--------|----------------|------------------|
| مكان التثبيت | `android/build/` | `get_android_build_directory()` تُعيد `<gradle_build_directory>/build`، فأي قيمة غير فارغة في الـ preset تُلحق `build` مرة ثانية ⇒ `android/build/build/` ⇒ «Android build template not installed» |
| قيمة الـ preset | `gradle_build/gradle_build_directory=""` (الافتراضي) | أي مسار صريح يُزيح الفحص عن مكان القالب |
| بصمة `.build_version` | `4.7.2.stable` = `GODOT_VERSION_FULL_CONFIG` | `godot --version` يطبع `4.7.2.stable.official.ed1daf0bf`؛ اللاحقة `.official.<hash>` ليست جزءًا من المقارنة ⇒ «Android build version mismatch» |

### ما صار ممكنًا بهذا المسار

- `minSdk`/`targetSdk` من الـ preset يُطبَّقان فعليًا (لم يعد هناك خطأ «only when Use Gradle Build is enabled»).
- `AndroidManifest.xml` و`res/` قابلان للتعديل داخل المشروع.
- APK أكبر (≈80 MB مقابل ≈28 MB) لأن بناء Gradle يضمّ مكتبات Java/Kotlin الكاملة؛ هذا طبيعي في Debug.

### الأدلة

- التشغيل `47733045431`: الخطوات 1–20 كلها نجحت.
- `RakanWS-debug.apk` = 80,499,382 بايت، `versionCode=163`، `package=studio.rakan.ws`، `native-code: arm64-v8a`.
- التعليقات: `ExportRoute :: gradle build`, `GradleTemplate :: android/build/build.gradle=yes, version=4.7.2.stable`.

### ما لم يُثبت بعد

- **لم يُثبت التثبيت والتشغيل على جهاز حقيقي** — الوكيل لا يملك جهازًا.
- المشاركة عبر `FileProvider` لم تُنفّذ بعد؛ الكود الحالي يستخدم `Intent` مع
  `JavaClassWrapper`، وسقوطه إلى الحافظة موثّق في §3.1.

## 2.2 إضافة Android v2 — إثبات مسار AAR

يحتوي `addons/rakan_android_bridge/` على إضافة Godot Android v2 مصغّرة:

- `android/bridge/` يبني Java library إلى AAR باستعمال واجهة Godot 4.7.2 الرسمية.
- `AndroidManifest.xml` يسجّل `org.godotengine.plugin.v2.RakanAndroidBridge`.
- `export_plugin.gd` يمرّر AAR المحلي إلى تصدير Android؛ CI يبني نسختي Debug وRelease
  قبل التصدير (نجح ذلك في التشغيل `47745430751`).
- فاحص AAR يتحقق من وجود Manifest و`classes.jar` والفئة المهيئة، ثم يتحقق فحص APK
  من دمج بيانات الإضافة في Manifest؛ الوظائف الثلاث نجحت في التشغيل نفسه.

الـ singleton لا يقدّم حاليًا سوى `getBridgeVersion()`؛ **لا FileProvider ولا
MediaCodec ولا مشاركة ملفات حقيقية**. هذا الإثبات يثبت سلسلة البناء/الدمج فقط، لا
تحميل الإضافة وقت التشغيل على جهاز. المخرج AAR غير ملتزم بـGit؛ يُعاد بناؤه في CI.

## 3. البناء المحلي (لمن يملك بيئة سطح مكتب لاحقًا)

```bash
# 1) Godot 4.7.2 + القوالب
bash tools/build/install_godot.sh          # يثبّت /usr/local/bin/godot
bash tools/build/install_templates.sh      # ~/.local/share/godot/export_templates/4.7.2.stable/

# 2) استيراد المشروع
godot --headless --path . --import

# 3) تشغيل الاختبارات
godot --headless --path . --script tests/run_tests.gd

# 4) تثبيت قالب Gradle وبناء إضافة Android v2
python3 tools/build/install_android_template.py
bash android/build/gradlew --no-daemon -p addons/rakan_android_bridge/android :bridge:assembleDebug
mkdir -p addons/rakan_android_bridge/bin
cp addons/rakan_android_bridge/android/bridge/build/outputs/aar/bridge-debug.aar \
  addons/rakan_android_bridge/bin/RakanAndroidBridge-debug.aar

# 5) مفتاح تصحيح ثم التصدير
bash tools/build/make_debug_keystore.sh /tmp/debug.keystore
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/tmp/debug.keystore
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
# الاسم مقفل في Godot 4.7.2 (export_plugin.h): PASSWORD لا PASS
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android

# 6) التصدير
mkdir -p build/android
godot --headless --path . --export-debug "Android Debug" build/android/RakanWS-debug.apk
```

لماذا env vars للمفتاح؟ لأن `export_presets.cfg` يُقرأ من المستودع — وكتابة كلمة مرور فيه
تعني دفعة ببيانات سرية (خطر أمني). Godot يدعم `get_or_env` لهذا الغرض.

---

## 3.1 ما يحتاجه نظام المشاركة (Share) على أندرويد

زر «مشاركة تقرير التشغيل» في شاشة التشخيص يستخدم `JavaClassWrapper` +
`AndroidRuntime` (‏Godot 4.7) لفتح قائمة مشاركة أندرويد، بلا إضافة خارجية وبلا
Java مكتوب يدويًا.

**قيد يجب معرفته:** المشاركة الحقيقية تمرّ عبر `FileProvider`، وهو يحتاج
`AndroidManifest` مخصّصًا مع `<provider>`. مسار Gradle وAAR أصبحا متاحين، لكن
إضافة `RakanAndroidBridge` الحالية مجرد إثبات تحميل/بناء ولا تنفّذ `FileProvider`.
لذلك لا ندّعي أن مشاركة الملفات تعمل على جهاز أندرويد:

- على الأجهزة قد ينجح `ACTION_SEND`، وقد يرفضه أندرويد بسبب `file://` غير المسموح.
- الكود يعالج ذلك: يجرّب `SEND` ثم `VIEW`، وإن فشل الاثنان يعرض السبب في السجل
  بدل أن ينهار.
- البديل الذي يعمل دائمًا: زر «حفظ التقرير في ملف» يكتب في `user://exports/`.

**ما الذي يرفع القيد؟** تنفيذ واجهات المشاركة في AAR، وإضافة `FileProvider`
مع `provider_paths.xml`، ثم اختبار المشاركة على جهاز حقيقي. ERR-019 مغلق؛ لم يعد
سببًا مانعًا، بينما بقاء `FileProvider` غير منفّذ قيد منتج منفصل.

## 4. التوقيع

| النوع | المصدر | ما يُلتزم |
|-------|--------|-----------|
| Debug (تطوير) | مفتاح مؤقت يُولّد في التشغيل | **لا شيء** — لا يدخل المستودع |
| Release (نشر) | أسرار GitHub (4 أسرار) | **لا شيء** |

### أسرار الإصدار (عند الحاجة لاحقًا)
`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_USER`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEYSTORE_ALIAS`
تُضاف في: Settings → Secrets and variables → Actions. **لا تُكتب في أي ملف بالمستودع.**
مفتاح الإصدار يجب أن يُحفظ نسخة احتياطية منه خارج GitHub أيضًا (فقدانه يمنع تحديث التطبيق للأبد).

---

## 5. متى تفشل البيانات عند التحديث؟ (الحفظ والترحيل)

- المشاريع تُحفظ في `user://projects/*.json` = مجلد خاص بالتطبيق على الجهاز
  (المسار الفعلي يظهر في شاشة التشخيص: «مجلد البيانات»).
- تحديث التطبيق بنفس `package/unique_name` (`studio.rakan.ws`) **لا يحذف** هذا المجلد.
- كل مشهد يحمل `schema_version`؛ عند قراءة مشهد أقدم يعمل `ProjectStore.migrate()`:
  - نفس MAJOR وMINOR ≤ ⇒ تطبيع وترقية.
  - MAJOR مختلف ⇒ **رفض صادق** برسالة، لا تفسير خاطئ.
- `user_data_backup/allow=true` في التصدير ⇒ Android يمكنه نسخ بيانات التطبيق احتياطيًا.
- **لا** تستخدم `package/retain_data_on_uninstall` كحل أساسي؛ الاعتماد على التصدير اليدوي للمشهد.

---

## 6. قائمة تحقق قبل أي إصدار

- [ ] CI أخضر (المراحل الثلاث).
- [ ] `BUILD_INFO.txt` يحتوي SHA للالتزام الصحيح.
- [ ] الإصدار في `project.godot` و`RakanVersion.APP_VERSION` و`export_presets.cfg` متطابق
      (يفحصه `check_contracts.py` للاثنين الأولين).
- [ ] سجل `docs/operations/RELEASE_HISTORY.md` مُحدّث.
- [ ] اختبار التثبيت والتشغيل على جهاز حقيقي مُسجّل (هذا عمل صاحب المشروع).

---

## 7. الأخطاء الشائعة وحلولها

| العرض | السبب | الحل |
|-------|-------|------|
| `Android build template not installed` | القالب ليس في `android/build/` أو قيمة الـ preset ليست فارغة | شغّل `python3 tools/build/install_android_template.py` وتحقق من `android/.build_version` = `4.7.2.stable` |
| `A valid Java SDK path is required` | JDK غير 17 أو غير مضبوط | `setup-java@v4` بـ `17` |
| `sdkmanager: command not found` | خطوة setup-android مفقودة | أضفها قبل تثبيت الحزم |
| `Debug keystore not configured` | env vars ناقصة | شغّل `make_debug_keystore.sh` واضبط المتغيرات الثلاثة |
| فشل `unzip` للقوالب | تحميل ناقص | `--retry 5` موجود؛ أعد التشغيل |
| APK بلا `libgodot_android.so` | تصدير بلا قالب/نسخة خاطئة | تأكد من القوالب لنفس إصدار المحرك |
