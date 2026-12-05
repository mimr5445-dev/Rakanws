# فهرس الاعتماديات

**الغرض:** كل ما يعتمد عليه المشروع، إصداره المثبت، ترخيصه، ومخاطر ترقيته.
**القاعدة (دستور م.5):** لا اعتماد خارجي جديد دون فحص ترخيص وتوافق + ADR.

---

## 1. اعتماديات التشغيل

| الاعتمادية | الإصدار المثبت | الترخيص | الغرض | مصدرها | مخاطر الترقية |
|-------------|----------------|---------|-------|---------|----------------|
| **Godot Engine** | `4.7.2-stable` | MIT | محرك الرسوميات والواجهة | GitHub Releases (رسمي) | كسر توافق المشاهد/الإضافات؛ يحتاج ADR + إعادة تشغيل CI |
| **GDScript** | مضمّن في Godot | MIT | لغة الكود | — | مرتبط بترقية المحرك |
| **Cairo (خط)** | 400/700 من `@fontsource/cairo@5.3.0` | **OFL-1.1** | عرض العربية | npm → TTF بـ fonttools | لا خطر تقني؛ يجب الحفاظ على الترخيص والمصدر |
| Android Runtime | minSdk 24 · targetSdk 36 | — | منصة الإخراج | Google | سياسات Play مستقبلًا |

## 2. اعتماديات البناء (CI فقط، لا تُشحن)

| الاعتمادية | الإصدار | الترخيص | الغرض |
|-------------|---------|---------|-------|
| Ubuntu runner | latest | — | بيئة البناء |
| `actions/checkout` | v4 | MIT | جلب الكود |
| `actions/setup-python` | v5 | MIT | تشغيل المدققات |
| `actions/setup-java` | v4 | MIT | JDK 17 لـ Gradle |
| `android-actions/setup-android` | v3 | MIT | Android SDK |
| JDK | 17 (Temurin) | GPLv2+CE | AGP 8.6.1 |
| AGP / Gradle | 8.6.1 / 8.11.1 | Apache-2.0 | يأتيان مع قالب Godot |
| Android build-tools | 36.1.0 | — | `aapt2`, `apksigner` |
| Android NDK | 29.0.14206865 | — | بناء قالب Godot |
| CMake | 3.22.1 | BSD-3 | أداة NDK |
| `fonttools` (محلي، للتوليد فقط) | 4.69.1 | MIT | تحويل woff → ttf (لمرة واحدة) |
| `keytool` | JDK | — | مفتاح تصحيح مؤقت |

## 3. اعتماديات داخلية (وحدة ← وحدة)

```
version.gd         ← لا يعتمد على شيء
validation_report  ← لا يعتمد على شيء
event_schema       ← لا يعتمد على شيء
asset_definition   ← لا يعتمد على شيء
asset_registry     ← asset_definition, validation_report, version
scene_instance     ← لا يعتمد على شيء
scene_event        ← لا يعتمد على شيء
scene_document     ← scene_instance, scene_event, version
scene_validator    ← scene_document, event_schema, validation_report, asset_registry, version
timeline           ← scene_event
mesh_factory       ← asset_definition
camera_director    ← (Godot nodes فقط)
audio_director     ← asset_definition, asset_registry
effects_director   ← asset_definition, asset_registry, mesh_factory
scene_runtime      ← كل ما سبق
project_store      ← scene_document, version
studio_screen      ← scene_runtime, project_store, ui_theme, app_state
diagnostics_screen ← scene_runtime, asset_registry, app_state, version
app.gd             ← asset_registry, app_state, الشاشتان
```

**لا اعتماد معاكس** من `core/` إلى `studio/` أو `app/` (يُفحص بالمراجعة، بـ `grep`).

## 4. ما ليس في المشروع (عن قصد)

| غير موجود | السبب |
|-----------|-------|
| GUT / gdUnit4 | هيكل اختبار داخلي كافٍ (D-007) |
| أي GDExtension | لا حاجة قبل قياس الأداء |
| FFmpeg للهاتف | يعتمد على المسار A (MediaCodec) |
| محرر نصوص خارجي | Godot TextEdit/CodeEdit |
| مكتبة UI خارجية | Control nodes + `UITheme` |
| Crash reporting SaaS | لا أسرار ولا اعتمادية خارجية الآن |

## 5. حدود ترخيص مهمة

- **Cairo OFL-1.1:** يجوز التضمين والتعديل والاستخدام التجاري، بشرط عدم بيع الخط منفردًا
  والحفاظ على الإشعار. انظر `resources/fonts/LICENSE.md`.
- **Godot MIT:** يجوز التوزيع التجاري؛ يجب تضمين إشعار الترخيص في التطبيق (بند مفتوح للإضافة
  في شاشة "حول" قبل النشر).
- **الأصول المولّدة داخليًا:** ملك المشروع (مذكورة `license: Proprietary — RakanWS` في الحزم).
