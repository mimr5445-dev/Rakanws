# سجل التغييرات

## [0.1.0] — 2026-12-05

### أُضيف
- خط CI كامل يعمل فعليًا: فحوصات ثابتة + استيراد Godot + مجموعة الاختبارات + بناء APK.
- 5 مدققات ثابتة، منها `check_gdscript_variant.py` و`check_build_scripts.py`.

### أُصلح (كل بند ظهر من تشغيل CI حقيقي، لا من قراءة كود)
- سكربتات `tools/build/` كانت مستبعدة من Git بسبب نمط `build/` (ERR-014).
- `camera_shot` في المشهد التجريبي كان يضع معرّف العنصر في `target` (ERR-015).
- استنتاج Variant في `camera_director.gd` منع ترجمة `SceneRuntime` كاملًا (ERR-016).
- أخطاء استنتاج في `tests/run_tests.gd` (ERR-017).
- خلط حزم الاختبار بحزم المحتوى في `Fixtures` (ERR-018).
- `android-actions/setup-android@v3` لا يعمل على صور التشغيل الحالية (ERR-020).
- اسم متغيّر كلمة مرور مفتاح التصحيح: `..._PASSWORD` لا `..._PASS` (ERR-021).
- تجاوز min/target SDK يتطلب Gradle، وقد أُعيد تفعيله بعد نجاح المسار (ERR-019).

### تغيّر
- `use_gradle_build=true`: يُبنى APK ببناء Gradle كامل. القالب يُثبَّت بسكربت لا بالمحرر. التفاصيل في `docs/ANDROID_BUILD.md` §2.1.

### لم يُنفّذ بعد
- التثبيت على جهاز، اللمس، الأداء، الذاكرة.
- تصدير MP4.

**الغرض:** ماذا تغيّر في كل إصدار/دفعة.
**الصيغة:** Keep a Changelog + SemVer. الأنواع: `Added`, `Changed`, `Fixed`, `Removed`, `Breaking`.

---

## [Unreleased]

### Added
- إضافة Godot Android v2 مصغّرة وتهيئة CI لبناء AAR والتحقق من دمج بياناتها في APK؛ لم يُنفّذ CI بعد لهذه الدفعة، ولا تتضمن الإضافة FileProvider أو MediaCodec.
- **البنية التوثيقية الكاملة:** `AGENTS.md`، الدستور، 12 وثيقة نظام، 8 استراتيجيات، 6 فهارس، 5 سجلات.
- **ADR-0001:** تثبيت Godot Engine 4.7.2-stable + GDScript + Mobile renderer.
- **مشروع Godot:** `project.godot` (mobile، 1280×720، stretch canvas_items، autoload AppState).
- **تصدير Android:** `export_presets.cfg` (debug + release، arm64-v8a، minSdk 24، targetSdk 36، `studio.rakan.ws`).
- **خط عربي:** Cairo (OFL-1.1) مضمّن، مع `UITheme` عربي أولًا وأهداف لمس 48 px.
- **نواة المحرك:**
  - `AssetRegistry` + `AssetDefinition` (حزم مكتشفة، منع تكرار المعرّفات، حل التبعيات).
  - `SceneDocument`/`SceneInstance`/`SceneEvent` (بيانات فقط، تحفظ الحقول المجهولة).
  - `EventSchema` — جدول مغلق لـ 11 نوع أمر.
  - `SceneValidator` — 13 عائلة فحص، تقرير مفهوم قابل للعرض.
  - `Timeline` — الزمن الوحيد (play/pause/resume/stop/seek/speed/loop/تبعيات/توازي).
  - `SceneRuntime` — منفّذ حقيقي مرتبط بزمن المشهد (حركة، مقذوفات، مؤثرات، صوت، كاميرا).
  - `CameraDirector` / `AudioDirector` / `EffectsDirector` — تخصصات مستقلة.
  - `MeshFactory` — المكان الوحيد لتحويل `representation` إلى Godot nodes.
- **الاستوديو اللمسي:** مساحة عرض 3D، مكتبة أنواع، لوحة خصائص، خط زمني بشرائح، شريط سحب،
  تحديد وسحب العناصر على الأرض، تشغيل/إيقاف/إعادة، سرعة، حفظ/استيراد/تصدير.
- **`ProjectStore`:** حفظ في `user://projects`، قائمة مشاهد، import/export، بداية ترحيل مخططات.
- **شاشة التشخيص:** إصدار/مشغّل/منصة/أصول/مسار بيانات + تحقق ذاتي بمشهد حقيقي + قياس إطارات.
- **حزم أصول:** 3 حزم (17 أصلًا): آليات 2، بيئة/شخصية/عناصر/مقذوف 4، مؤثرات/صوت/موسيقى/كاميرا/انتقال 11.
- **مشهد تجريبي:** `vertical_slice_01.json` (20 حدثًا: كاميرا، حركة، دوران، إطلاق، وميض، ارتطام، صوت، موسيقى، انتقال) + حالة سلبية.
- **عقود JSON Schema:** `scene.schema.json`, `pack.schema.json`.
- **87 حالة اختبار** في 6 ملفات (timeline، validator، registry، store، runtime، contracts) + هيكل اختبار خفيف بلا اعتماديات.
- **مدققات ثابتة:** `validate_json.py`, `check_asset_refs.py`, `check_contracts.py`, `check_docs_index.py`.
- **CI:** ثلاث مراحل (static → godot-tests → android-apk) مع فحص أن APK يحتوي `libgodot_android.so`.
- **سكربتات بناء:** `install_godot.sh`, `install_templates.sh`, `make_debug_keystore.sh`.
- **أدوات أصول:** `generate_placeholder_audio.py` (أصوات بديلة مولّدة).

### Changed
- `README.md` أصبح دليلًا كاملًا بدل سطر واحد.

### Known gaps
- لم يُشغّل Godot محليًا في بيئة الوكيل (شبكة محجوبة) — كل شيء جاهز للتحقق في CI.
- APK لم يُبنَ بعد. الأداء واللمس وتصدير الفيديو غير مثبتة. انظر `ERROR_LOG.md` (LIM-009، LIM-010).

---

## [0.1.0] — 2026-12-05
الدفعة التأسيسية. أول إصدار قابل للبناء.
