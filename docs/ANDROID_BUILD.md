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
| `android-apk` | قوالب، JDK 17، Android SDK، keystore مؤقت، تصدير Gradle | غياب APK، غياب `libgodot_android.so` |

**التحقق أن التطبيق ليس «WebView مغلّف»:** يُفحص أن APK يحتوي `lib/arm64-v8a/libgodot_android.so`
و`assets/_cl_*` (حزمة المشروع المصدّرة).

---

## 2.1 مسار التصدير المعتمد الآن (قالب جاهز، بلا Gradle)

**القرار:** يُصدَّر APK بقالب التصدير الجاهز (`gradle_build/use_gradle_build=false`).

**الدليل:** في 4.7.2 يتوقّف `# لا تشغّله: يتوقّف بلا خرج في 4.7.2 headless (ERR-019)
# godot --headless --path . --install-android-build-template`
عند تنزيل تبعيات Gradle بلا أي سطر خرج لأكثر من 13 دقيقة، ويتجاهل SIGTERM
(لا يُقتل إلا بمهلة الخطوة). جُرّب فعليًا في CI مرتين قبل استبعاده — التفاصيل في
`docs/operations/ERROR_LOG.md` (ERR-019).

**ما يعمل بهذا المسار:** بناء Debug APK موقّع بمفتاح تصحيح مؤقت، arm64-v8a،
محتوى المشروع داخل `assets/`، والتحقق عبر `aapt2 dump badging` داخل CI.

**ما لا يعمل بهذا المسار (قيود معروفة):**
- لا تُطبَّق `gradle_build/min_sdk` أو `target_sdk` — التصدير يفشل بـ
  `"Min SDK" can only be overridden when "Use Gradle Build" is enabled`.
  القيم الفعلية هي قيم القالب: `minSdk 24`، `targetSdk 36`، `compileSdk 36`.
- لا صلاحيات مخصّصة، ولا إضافات Gradle، ولا Java/Kotlin مكتوب يدويًا.
- لا AAB ولا `export_format` متعدد.

**المطلوب لرفع القيود:** بيئة تنفّذ Gradle بلا تعليق (cache لتبعيات Gradle، أو صورة
`barichello/godot-ci`، أو runner بصلاحية شبكة أوسع). عند نجاحها يُعاد
`use_gradle_build=true` وتُعاد قيم min/target SDK.

## 3. البناء المحلي (لمن يملك بيئة سطح مكتب لاحقًا)

```bash
# 1) Godot 4.7.2 + القوالب
bash tools/build/install_godot.sh          # يثبّت /usr/local/bin/godot
bash tools/build/install_templates.sh      # ~/.local/share/godot/export_templates/4.7.2.stable/

# 2) استيراد المشروع
godot --headless --path . --import

# 3) تشغيل الاختبارات
godot --headless --path . --script tests/run_tests.gd

# 4) مفتاح تصحيح (قالب Gradle غير مستخدم — انظر §2.1)
# لا تشغّله: يتوقّف بلا خرج في 4.7.2 headless (ERR-019)
# godot --headless --path . --install-android-build-template
bash tools/build/make_debug_keystore.sh /tmp/debug.keystore
export GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/tmp/debug.keystore
export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
# الاسم مقفل في Godot 4.7.2 (export_plugin.h): PASSWORD لا PASS
export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android

# 5) التصدير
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
`AndroidManifest` مخصّصًا مع `<provider>` — وهذا يحتاج **بناء Gradle**، وهو المسار
المعطَّل مؤقتًا (ERR-019). لذلك:

- على الأجهزة قد ينجح `ACTION_SEND`، وقد يرفضه أندرويد بسبب `file://` غير المسموح.
- الكود يعالج ذلك: يجرّب `SEND` ثم `VIEW`، وإن فشل الاثنان يعرض السبب في السجل
  بدل أن ينهار.
- البديل الذي يعمل دائمًا: زر «حفظ التقرير في ملف» يكتب في `user://exports/`.

**ما الذي يرفع القيد؟** حل مسار Gradle، ثم إضافة `FileProvider` في
`AndroidManifest` مع `provider_paths.xml`. مسجّل كبند في `docs/operations/ERROR_LOG.md`
تحت ERR-019.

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
| `Android build template not installed` | لم يُشغّل `--install-android-build-template` | نفّذ الأمر قبل التصدير |
| `A valid Java SDK path is required` | JDK غير 17 أو غير مضبوط | `setup-java@v4` بـ `17` |
| `sdkmanager: command not found` | خطوة setup-android مفقودة | أضفها قبل تثبيت الحزم |
| `Debug keystore not configured` | env vars ناقصة | شغّل `make_debug_keystore.sh` واضبط المتغيرات الثلاثة |
| فشل `unzip` للقوالب | تحميل ناقص | `--retry 5` موجود؛ أعد التشغيل |
| APK بلا `libgodot_android.so` | تصدير بلا قالب/نسخة خاطئة | تأكد من القوالب لنفس إصدار المحرك |
