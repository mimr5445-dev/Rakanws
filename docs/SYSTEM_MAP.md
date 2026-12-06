# خريطة النظام

**الغرض:** إجابة سريعة: «أين يوجد هذا؟» و«ما الذي يتأثر إذا غيّرت ذاك؟».
**المصدر:** شجرة الملفات الفعلية.
**المسؤولية:** تُحدَّث مع كل مجلد جديد.

---

## 1. الشجرة مع المسؤوليات

```
Rakan-war01/
├── AGENTS.md                  ← نقطة الدخول الإلزامية لكل وكيل
├── README.md                  ← شرح المشروع والتشغيل
├── project.godot              ← إعدادات Godot (المحرك/العرض/الفيزياء/autoload)
├── export_presets.cfg         ← إعدادات تصدير Android (debug + release)
├── icon.svg
│
├── scenes/                    ← مشاهد الجذر (ملفات .tscn صغيرة؛ الواجهة تُبنى بالكود)
│   ├── app/main_app.tscn            ← المشهد الرئيسي
│   ├── app/diagnostics_screen.tscn  ← شاشة التشخيص
│   └── studio/studio_screen.tscn    ← الاستوديو
│
├── scripts/
│   ├── app/                   ← الغلاف: الدورة، التوجيه، الحفظ
│   │   ├── app.gd                   ← الجذر: تحميل الحزم + التوجيه
│   │   ├── app_state.gd             ← حالة مشتركة + عينات الأداء
│   │   ├── app_state_autoload.gd    ← تسجيل autoload
│   │   ├── project_store.gd         ← user://projects + الترحيل + استيراد/تصدير
│   │   └── diagnostics_screen.gd    ← بيئة/أصول/أداء/تحقق ذاتي
│   │
│   ├── core/                  ← المحرك — لا يعرف الواجهة ولا أصلًا بعينه
│   │   ├── version.gd               ← الإصدارات (تطبيق/مخطط/أصل)
│   │   ├── asset_registry/          ← AssetDefinition, AssetRegistry
│   │   ├── scene_document/          ← SceneDocument, SceneInstance, SceneEvent
│   │   ├── event_system/            ← EventSchema (جدول الأوامر = عقد مشترك)
│   │   ├── validation/              ← ValidationReport, SceneValidator
│   │   ├── timeline/                ← Timeline (الزمن الوحيد)
│   │   ├── scene_runtime/           ← SceneRuntime, MeshFactory, Projectile
│   │   ├── camera/                  ← CameraDirector
│   │   ├── audio/                   ← AudioDirector
│   │   └── effects/                 ← EffectsDirector
│   │
│   ├── studio/                ← العرض والتحرير اللمسي
│   │   ├── studio_screen.gd         ← مساحة عرض + مكتبة + خصائص + خط زمني + نقل
│   │   └── ui/ui_theme.gd           ← الثيم، الخط، أحجام اللمس
│   │
│   └── platform/android/      ← (محجوز) تكاملات أصلية عند الضرورة
│
├── content/asset_packs/       ← مكتبات الأصول (بيانات فقط)
│   ├── core_vehicles/pack.json      ← آليات (2)
│   ├── core_world/pack.json         ← بيئة/شخصية/عناصر/مقذوف (4)
│   └── core_fx/pack.json + audio/   ← مؤثرات/أصوات/موسيقى/كاميرا/انتقال (11)
│
├── demo_scenarios/            ← مشاهد جاهزة
│   ├── vertical_slice_01.json       ← المشهد التجريبي الكامل (20 حدثًا)
│   └── invalid_unknown_asset.json   ← حالة سلبية للاختبار
│
├── schemas/                   ← العقود القابلة للفحص آليًا
│   ├── scenarios/scene.schema.json
│   └── assets/pack.schema.json
│
├── resources/                 ← خطوط (Cairo) — تُضاف مواد/تظليل/نسيج لاحقًا
├── tests/                     ← 6 ملفات، 87 حالة
├── tools/
│   ├── validators/            ← 4 مدققات Python تعمل في CI
│   ├── asset_importers/       ← توليد أصوات بديلة
│   └── build/                 ← تثبيت Godot/القوالب/المفتاح
├── agent_guides/              ← مهارات الوكلاء (إنتاج + تطوير + دليل مخرج + كتالوج)
├── docs/                      ← الدستور، المعمارية، الأنظمة، السجلات، الفهارس، الاستراتيجيات
└── .github/workflows/ci.yml   ← مصنع البناء (static → tests → APK)
```

---

## 2. مصفوفة التأثير — «إذا غيّرت X، راجع Y»

| إذا غيّرت | راجع أيضًا |
|-----------|-------------|
| `event_schema.gd` | `schemas/scenarios/scene.schema.json`، `docs/SCENE_FORMAT.md`، `SceneRuntime._dispatch`، اختبارات المدقق، `check_contracts.py` |
| `scene_document.gd` | `ProjectStore` (حفظ/ترحيل)، كل الاختبارات، `SCENE_FORMAT.md` |
| `timeline.gd` | `SceneRuntime`، `tests/unit/test_timeline.gd`، `TIMELINE_SYSTEM.md` |
| `scene_runtime.gd` | `studio_screen.gd`، `diagnostics_screen.gd`، اختبارات التكامل |
| `asset_definition.gd` | كل `pack.json`، `MeshFactory`، `ASSET_INDEX.md`، مدقق `check_asset_refs.py` |
| `mesh_factory.gd` | `pack.schema.json` (kind)، كل الأصول التي تستخدم النوع الجديد |
| `ui_theme.gd` | كل شاشات `scripts/app` و`scripts/studio` |
| `project.godot` | `export_presets.cfg`، `check_contracts.py` (الإصدار)، `ADR-0001` (المشغّل) |
| `export_presets.cfg` | `ANDROID_BUILD.md`، `ci.yml` |
| `pack.json` (أي حزمة) | `ASSET_INDEX.md`، المشاهد التي تستخدم الأصل |

---

## 3. تدفق الملفات في العمليات الأساسية

**تشغيل مشهد:**
`App._boot` → `AssetRegistry.load_packs` → `StudioScreen.load_document` →
`SceneRuntime.load_document` → `SceneValidator.validate` → `_rebuild_world` →
`Timeline.configure` → `play()` → `_dispatch` → Directors.

**حفظ:**
`StudioScreen._on_save` → `ProjectStore.save` → `SceneDocument.save_to_file` → `user://projects/*.json`.

**بناء:**
`git push` → `ci.yml` → static → godot-tests → android-apk → Artifact (`RakanWS-debug-apk`).

---

## 4. الأماكن المحجوزة (موجودة، بلا تنفيذ)

| المسار | لما ستُستخدم |
|--------|--------------|
| `scripts/platform/android/` | إضافة MediaCodec لتصدير الفيديو |
| `content/{environments,characters,vehicles,maps,animations,effects,audio,music,cameras}/` | أصول حقيقية (تبقى معرّفاتها كما هي) |
| `resources/{materials,shaders,textures}` | أصول فنية |
| `tools/asset_importers/` | استيراد glb/psd/تسجيلات صوتية |
| `tests/performance/` | قياسات آلية (تحتاج جهازًا) |
