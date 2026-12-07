# فهرس المكونات

**الغرض:** كل وحدة برمجية: مسؤوليتها، عقدها، من يستهلكها، اختبارها.
**المسؤولية:** قبل تعديل وحدة، اقرأ صفها هنا لتعرف من سيتأثر.

---

## نواة (`scripts/core/`)

| الوحدة | المسؤولية | العقد (العام) | يستهلكها | اختبارها |
|--------|------------|----------------|----------|-----------|
| `version.gd` | إصدارات التطبيق/المخطط/الأصل | `APP_VERSION`, `SCENE_SCHEMA_VERSION`, `is_schema_compatible`, `meets_min_app_version` | كل النظام، المدققات | `test_scenario_contracts` |
| `asset_definition.gd` | عقد الأصل في الذاكرة | `from_dict`, `has_attachment`, `attachment_world_offset`, `has_animation`, `supports` | Registry, Runtime, Directors, Studio | `test_asset_registry` |
| `asset_registry.gd` | اكتشاف الحزم والاستعلام | `load_packs`, `get_asset`, `has`, `ids_of_type`, `all`, `load_report` | Runtime, Validator, Studio, Diagnostics | `test_asset_registry` |
| `scene_instance.gd` | عنصر داخل المشهد | `from_dict`/`to_dict`، حقول الموضع/الدوران/المقياس | SceneDocument, Runtime, Studio | `test_scene_validator`, integration |
| `scene_event.gd` | حدث زمني | `from_dict`/`to_dict`، `id/type/time_ms/target/depends_on/track/params` | Timeline, Runtime, Validator | `test_timeline`, `test_scene_validator` |
| `scene_document.gd` | النموذج الكامل | `from_dict`, `to_dict`, `save_to_file`, `load_from_file`, `events_in_order`, `add_instance` | Runtime, Store, Studio | `test_scene_validator`, `test_project_store`, `test_scenario_contracts` |
| `event_schema.gd` | جدول الأوامر المصرّح بها | `TYPES`, `is_known`, `required_params`, `optional_params`, `target_kind`, `value_matches` | Validator, Runtime, `check_contracts.py` | `test_scene_validator`, `test_scenario_contracts` |
| `validation_report.gd` | بنية نتيجة التحقق | `error`, `warning`, `is_valid`, `summary`, `issues` | كل مدقق، Studio, Diagnostics | `test_scene_validator` |
| `scene_validator.gd` | التحقق قبل التشغيل | `validate(doc, registry) -> ValidationReport` | Runtime, Studio, Diagnostics, tests | `test_scene_validator` (24) |
| `timeline.gd` | الزمن الوحيد | `configure`, `play/pause/resume/stop/reset/seek/set_speed`, `process(delta_ms)`, إشارات | Runtime, Studio, tests | `test_timeline` (19) |
| `scene_runtime.gd` | تنفيذ المشهد | `load_document`, `play/pause/resume/stop/seek`, `spawn_dynamic`, `set_instance_position`, `instance_node` | Studio, Diagnostics, tests | `test_runtime_playback` (13) |
| `mesh_factory.gd` | representation → Node3D | `build(asset)`, `build_ground` | Runtime, Studio | عبر integration |
| `projectile.gd` | حالة مقذوف | حقول: `node`, `velocity`, `age_s`, `life_s`, `on_impact` | Runtime | `test_shoot_spawns_a_projectile` |
| `camera_director.gd` | التصوير | `bind`, `set_base`, `play_shot`, `shake`, `update` | Runtime | جزئي (حدث فقط) — **بند مفتوح** |
| `audio_director.gd` | الصوت | `setup`, `play`, `preload_assets`, `stop_all`, `restore` | Runtime | جزئي (لا انهيار) — **بند مفتوح** |
| `effects_director.gd` | المؤثرات | `setup`, `spawn`, `update`, `clear`, `live_count` | Runtime | جزئي (عبر الإطلاق) — **بند مفتوح** |

## الغلاف والواجهة (`scripts/app/`, `scripts/studio/`)

| الوحدة | المسؤولية | العقد | اختبارها |
|--------|------------|-------|-----------|
| `app.gd` | تحميل الحزم، التوجيه، Android back | `show_studio`, `show_diagnostics` | غير مُختبر آليًا (UI) |
| `app_state.gd` | حالة مشتركة + عينات أداء | `sample_frame`, `average_frame_ms`, `fps_estimate` | غير مُختبر |
| `project_store.gd` | حفظ/تحميل/استيراد/تصدير/ترحيل | `list_scenes`, `save`, `load_scene`, `migrate`, `import_scenario`, `export_scenario` | `test_project_store` (9) |
| `file_sharing.gd` | مشاركة تقرير التشغيل عبر قائمة مشاركة أندرويد (JavaClassWrapper + AndroidRuntime؛ لا يعتمد حتى الآن على الإضافة الجديدة) | `share`, `is_android` | منطق الحماية مُختبر؛ ظهور القائمة يحتاج جهازًا |
| `addons/rakan_android_bridge/` | نواة Godot Android v2: AAR + manifest + export hook؛ probe فقط، بلا ميزات مشاركة/فيديو | singleton `RakanAndroidBridge.getBridgeVersion()` بعد تحميله على Android | فحص المصدر/AAR ودمج manifest في CI؛ تحميل singleton يتطلب جهازًا |
| `diagnostics_screen.gd` | بيئة/أصول/أداء + تحقق ذاتي | — | غير مُختبر (يُختبر يدويًا) |
| `studio_screen.gd` | الاستوديو اللمسي | — | غير مُختبر آليًا (UI) |
| `ui_theme.gd` | الثيم والخط وأهداف اللمس | `get_theme`, `touch_button`, `heading`, `dim` | غير مُختبر |

> **إفصاح:** لا يوجد نظام اختبار واجهة (headless UI tests) في هذه المرحلة. البنود غير المُختبرة
> مثبتة بالتصميم لا بالتشغيل. مسجلة في `ERROR_LOG.md` كبنود مفتوحة.

---

## الملفات المشتركة الحسّاسة (تحتاج مراجعة إلزامية)

| الملف | لماذا حسّاس |
|-------|-------------|
| `scripts/core/event_system/event_schema.gd` | تغييره يغيّر ما يمكن تشغيله |
| `schemas/scenarios/scene.schema.json` | عقد خارجي للوكلاء والأدوات |
| `scripts/core/timeline/timeline.gd` | كل شيء في المحرك يعتمد على الزمن |
| `export_presets.cfg` + `.github/workflows/ci.yml` | تعطيلهما يوقف إنتاج APK |
| `project.godot` | تغيير المشغّل/الإصدار يكسر القرار المعماري |
