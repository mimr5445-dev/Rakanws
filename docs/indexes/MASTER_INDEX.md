# الفهرس الرئيسي

**الغرض:** خريطة كل وثيقة/ملف مؤثر ووظيفته. لا وثيقة بلا مدخل هنا.
**يفحصه:** `tools/validators/check_docs_index.py` (يفشل CI إن كان هناك ملف غير مفهرس).
**المسؤولية:** أي ملف جديد يُضاف هنا في نفس الالتزام.

---

## 1. نقطة الدخول

| الملف | الوظيفة |
|-------|---------|
| `AGENTS.md` | بروتوكول الدخول الإلزامي لكل وكيل (اقرأه أولًا) |
| `README.md` | شرح المشروع، التشغيل، البناء، الحالة |
| `docs/PROJECT_CONSTITUTION.md` | القواعد العليا غير القابلة للتجاوز |
| `docs/PROJECT_VISION.md` | ماذا نبني ولمن وما ليس هذا المشروع |
| `docs/ROADMAP.md` | المهام المرقّمة وحالتها وبوابات المراحل |
| `docs/AGENT_PROTOCOL.md` | دورة العمل متعدد الوكلاء وملكية الملفات |
| `docs/CONTRIBUTION_RULES.md` | قواعد المساهمة والمراجعة والدمج |

## 2. المعمارية والعقود

| الملف | الوظيفة |
|-------|---------|
| `docs/ARCHITECTURE.md` | الطبقات، تدفق البيانات، جدول العقود، قرارات مضمّنة |
| `docs/SYSTEM_MAP.md` | الشجرة مع المسؤوليات + مصفوفة «إذا غيّرت X راجع Y» |
| `docs/SCENE_FORMAT.md` | **الصيغة المعيارية للسيناريو** + جدول 11 أمرًا + قواعد التحقق |
| `docs/ASSET_SYSTEM.md` | تعريف الأصول، الأنواع، مسارات الإضافة التسعة، الحزم |
| `docs/TIMELINE_SYSTEM.md` | الزمن الوحيد، قواعد الإطلاق، الحتمية |
| `docs/CAMERA_SYSTEM.md` | أنماط التصوير واللقطات المسجلة |
| `docs/AUDIO_SYSTEM.md` | التوقيت، البركة، النواقل، البدائل المولّدة |
| `docs/EFFECTS_SYSTEM.md` | المؤثرات، الأنماط، دورة الحياة |
| `docs/ENGINE_DECISION.md` | ملخص قرار المحرك |
| `docs/adr/ADR-0001-engine-and-platform.md` | **ADR المحرك والمنصة** (ملزم) |

## 3. البناء والاختبار والإخراج

| الملف | الوظيفة |
|-------|---------|
| `docs/ANDROID_BUILD.md` | متطلبات Godot 4.7.2، البناء السحابي/المحلي، التوقيع، الترحيل، حلول الأخطاء |
| `docs/TESTING_STRATEGY.md` | الهرم، 87 حالة، ما يُغطّى وما لا يُغطّى، أهداف الأداء |
| `docs/VIDEO_EXPORT.md` | دراسة تصدير MP4، المسارات، واجهة المصدر، شروط إثبات النجاح |
| `.github/workflows/ci.yml` | المصنع: static → godot-tests → android-apk |
| `export_presets.cfg` | إعدادات تصدير Android (debug/release) |

## 4. السجلات (Operations)

| الملف | الوظيفة |
|-------|---------|
| `docs/operations/WORK_LOG.md` | ما نُفّذ فعلًا، اختباراته، بنود مفتوحة للوكيل التالي |
| `docs/PHONE_DEVELOPMENT.md` | التطوير من الهاتف: القدرات الحقيقية، محرر أندرويد، استكشاف الأخطاء |
| `docs/operations/DEVICE_TEST_CHECKLIST.md` | قائمة تجربة الهاتف: 5 محاور، نتائج قابلة للإصلاح |
| `docs/operations/HANDOFF_2026-12-06_ENVIRONMENT.md` | تقرير تجهيز البيئة: الجرد، الأدوات، ما لم يُنفَّذ وسببه |
| `docs/operations/HANDOFF_2026-12-05_CI_VERIFIED.md` | تقرير التسليم: APK حقيقي، 87 اختبارًا ناجحًا، وما لم يُنفَّذ |
| `docs/operations/ERROR_LOG.md` | أخطاء حقيقية (OPEN/FIXED) + قيود معروفة (KNOWN-LIMITATION) |
| `docs/operations/CHANGELOG.md` | ماذا تغيّر في كل إصدار |
| `docs/operations/DECISION_LOG.md` | 15 قرارًا معماريًا + 5 قرارات معلّقة |
| `docs/operations/RELEASE_HISTORY.md` | كل بناء: الإصدار، الالتزام، الحالة، البصمة |
| `docs/operations/HANDOFF_TEMPLATE.md` | قالب تقرير التسليم الإلزامي |

## 5. الفهارس

| الملف | الوظيفة |
|-------|---------|
| `docs/indexes/MASTER_INDEX.md` | هذا الملف |
| `docs/indexes/COMPONENT_INDEX.md` | كل وحدة برمجية: عقدها، من يستهلكها، اختبارها |
| `docs/indexes/ASSET_INDEX.md` | 17 أصلًا: المعرّف، النوع، نقاط الارتباط، الاستخدام |
| `docs/indexes/INSTRUCTION_INDEX.md` | التعليمات الأربع الرسمية وإجراءاتها |
| `docs/indexes/SKILL_INDEX.md` | مهارات الوكلاء المتاحة ومتى تُستخدم |
| `docs/indexes/DEPENDENCY_INDEX.md` | اعتماديات المشروع (محرك، خط، أدوات CI) وتراخيصها |

## 6. الاستراتيجيات

| الملف | الوظيفة |
|-------|---------|
| `docs/strategies/CORE_ENGINE_STRATEGY.md` | تطوير النواة دون كسر العقود |
| `docs/strategies/STUDIO_UI_STRATEGY.md` | واجهة الهاتف أولًا |
| `docs/strategies/SCENE_RUNTIME_STRATEGY.md` | تنفيذ السيناريو وتنفيذ الحركة |
| `docs/strategies/ASSET_LIBRARY_STRATEGY.md` | توسيع المكتبة بلا تضخّم |
| `docs/strategies/CAMERA_STRATEGY.md` | لغة تصوير قابلة للتوسّع |
| `docs/strategies/AUDIO_STRATEGY.md` | مزج وحتمية الصوت |
| `docs/strategies/EFFECTS_STRATEGY.md` | مؤثرات صحية على الهاتف |
| `docs/strategies/AI_INTEGRATION_STRATEGY.md` | توليد بواسطة وكلاء دون كسر الصيغة |

## 7. مهارات الوكلاء

| الملف | الوظيفة |
|-------|---------|
| `agent_guides/README.md` | كيف تعمل منظومة المهارات وحدودها |
| `agent_guides/development_skills/SKILL_AUTHORING.md` | مهارة إنشاء مهارة جديدة |
| `agent_guides/development_skills/SKILL_REVIEW.md` | مهارة مراجعة مهارة وتوافقها |
| `agent_guides/development_skills/ADD_ASSET.md` | مهارة إضافة أصل |
| `agent_guides/development_skills/ADD_EVENT_TYPE.md` | مهارة إضافة نوع حدث |
| `agent_guides/production_skills/WRITE_SCENARIO.md` | مهارة كتابة سيناريو |
| `agent_guides/production_skills/DIRECT_SHOT.md` | مهارة إخراج لقطة |
| `agent_guides/director_manual/README.md` | دليل المخرج: مبادئ وسلوكيات |
| `agent_guides/asset_catalog/README.md` | كتالوج الأصول المتاحة للوكلاء |

## 8. الكود

| المسار | الوظيفة |
|--------|---------|
| `scripts/core/version.gd` | إصدارات التطبيق/المخطط/الأصل |
| `scripts/core/asset_registry/asset_definition.gd` | عقد الأصل في الذاكرة |
| `scripts/core/asset_registry/asset_registry.gd` | اكتشاف الحزم والاستعلام |
| `scripts/core/scene_document/scene_document.gd` | النموذج + الحفظ/التحميل |
| `scripts/core/scene_document/scene_instance.gd` | عنصر داخل المشهد |
| `scripts/core/scene_document/scene_event.gd` | حدث زمني |
| `scripts/core/event_system/event_schema.gd` | **جدول الأوامر (عقد مشترك)** |
| `scripts/core/validation/validation_report.gd` | بنية تقرير التحقق |
| `scripts/core/validation/scene_validator.gd` | المدقق (13 عائلة فحص) |
| `scripts/core/timeline/timeline.gd` | الزمن الوحيد |
| `scripts/core/scene_runtime/scene_runtime.gd` | المنفّذ |
| `scripts/core/scene_runtime/mesh_factory.gd` | representation → Node3D |
| `scripts/core/scene_runtime/projectile.gd` | حالة مقذوف |
| `scripts/core/camera/camera_director.gd` | التصوير |
| `scripts/core/audio/audio_director.gd` | الصوت |
| `scripts/core/effects/effects_director.gd` | المؤثرات |
| `scripts/app/app.gd` | تحميل الحزم والتوجيه |
| `scripts/app/app_state.gd` | حالة مشتركة + عينات الأداء |
| `scripts/app/app_state_autoload.gd` | تسجيل autoload |
| `scripts/app/project_store.gd` | الحفظ/الترحيل/الاستيراد |
| `scripts/app/diagnostics_screen.gd` | التشخيص والتحقق الذاتي |
| `scripts/studio/studio_screen.gd` | الاستوديو اللمسي |
| `scripts/studio/ui/ui_theme.gd` | الثيم والخط وأهداف اللمس |
| `scenes/app/main_app.tscn` | المشهد الرئيسي |
| `scenes/app/diagnostics_screen.tscn` | مشهد التشخيص |
| `scenes/studio/studio_screen.tscn` | مشهد الاستوديو |
| `project.godot` | إعدادات المحرك |
| `icon.svg` | أيقونة التطبيق |

## 9. البيانات والعقود والأدوات

| المسار | الوظيفة |
|--------|---------|
| `schemas/scenarios/scene.schema.json` | عقد بنية المشهد |
| `schemas/assets/pack.schema.json` | عقد بنية حزمة الأصول |
| `content/asset_packs/core_vehicles/pack.json` | آليتان |
| `content/asset_packs/core_world/pack.json` | بيئة، شخصية، عنصران |
| `content/asset_packs/core_fx/pack.json` | مؤثرات، أصوات، موسيقى، لقطات كاميرا، انتقال |
| `demo_scenarios/vertical_slice_01.json` | المشهد التجريبي الكامل |
| `demo_scenarios/invalid_unknown_asset.json` | حالة سلبية (يجب أن تُرفض) |
| `resources/fonts/Cairo-Regular.ttf` | خط عربي (OFL) |
| `resources/fonts/Cairo-Bold.ttf` | خط عربي عريض (OFL) |
| `resources/fonts/LICENSE.md` | مصدر الخط وترخيصه |
| `tests/run_tests.gd` | مشغّل الاختبارات |
| `tests/framework/test_case.gd` | أساس الحالات والتحقق |
| `tests/framework/fixtures.gd` | حزم ومشاهد اختبار مؤقتة |
| `tests/unit/test_timeline.gd` | 19 حالة زمن |
| `tests/unit/test_scene_validator.gd` | 24 حالة تحقق |
| `tests/unit/test_asset_registry.gd` | 11 حالة سجل أصول |
| `tests/unit/test_project_store.gd` | 9 حالات حفظ/ترحيل |
| `tests/integration/test_runtime_playback.gd` | 13 حالة تشغيل مشهد فعلي |
| `tests/scenarios/test_scenario_contracts.gd` | 11 حالة عقود سيناريو |
| `tools/validators/validate_json.py` | فحص صحة كل JSON |
| `tools/validators/check_asset_refs.py` | فحص مراجع الأصول والارتباطات |
| `tools/validators/check_contracts.py` | منع انحراف الصيغة بين الكود/المخطط/الوثيقة |
| `tools/validators/check_docs_index.py` | التأكد أن كل وثيقة مفهرسة |
| `tools/validators/check_workflows.py` | تحليل YAML لكل وملف CI: يمنع فشل «workflow file issue» في 0 ثانية |
| `tools/validators/check_build_scripts.py` | يتأكد من وجود كل ملف يحتاجه CI (يمنع أثر `.gitignore` الصامت) |
| `_godot/README.md` | محرّر Godot داخل المستودع: القاعدة، الحدود، وطريقة الإضافة |
| `tools/build/fetch_godot_into_repo.sh` | يجلب المحرر والقوالب إلى `_godot/` ويحسب البصمات |
| `tools/build/audit_inventory.py` | جرد حيّ من الشجرة نفسها: وحدات، أسطر، اختبارات، أصول |
| `tools/build/local_check.sh` | يشغّل كل الفحوصات التي لا تحتاج Godot بأمر واحد |
| `tools/validators/check_gdscript_variant.py` | يمنع `var x := dict.get(...)` — استنتاج Variant خطأ ترجمة في هذا المشروع |
| `tools/validators/check_android_plugin.py` | يفحص تسجيل إضافة Godot Android v2، وبنية AAR عند تمرير `--aar` |
| `tools/build/install_godot.sh` | تثبيت Godot المثبّت |
| `tools/build/install_templates.sh` | تثبيت قوالب التصدير |
| `tools/build/make_debug_keystore.sh` | مفتاح تصحيح مؤقت |
| `tools/build/validate_scenes.gd` | فحص مسبق داخل Godot: JSON → مستند → مدقق (يعمل في CI قبل الاختبارات) |
| `tools/asset_importers/generate_placeholder_audio.py` | توليد أصوات بديلة |
