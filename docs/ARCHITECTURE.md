# معمارية RakanWS

**الغرض:** حدود الوحدات، تدفق البيانات، والعقود بين المكونات.
**المصدر:** الكود الفعلي في `scripts/core/` + ADR-0001.
**المسؤولية:** أي وكيل يضيف وحدة يجب أن يضعها في مكانها الصحيح هنا أولًا.

---

## 1. المبدأ المعماري

```
البيانات (JSON) ──> النموذج (SceneDocument) ──> المدقق (SceneValidator) ──> المنفذ (SceneRuntime)
                                                                              │
                              ┌───────────────────────────────────────────────┤
                              ▼                    ▼             ▼            ▼
                         Timeline          CameraDirector   AudioDirector  EffectsDirector
                       (الزمن الوحيد)        (الكاميرا)        (الصوت)       (المؤثرات)
```

ثلاث قواعد تحكم كل شيء:

1. **بيانات لا كود.** السيناريو ملف JSON. لا تنفيذ نصّي. الأنواع في جدول مغلق (`EventSchema`).
2. **زمن واحد.** `Timeline` يملك `playhead_ms`. لا مؤقت مستقل في أي مدير.
3. **الأصول بمعرّف.** `AssetRegistry` يعرف ما هو `vehicle.tank.medium_01`. المحرك لا يعرفه.

---

## 2. طبقات المشروع

| الطبقة | المجلد | مسؤوليتها | لا تعرف |
|--------|--------|------------|----------|
| **App shell** | `scripts/app/` | دورة حياة التطبيق، التوجيه بين الشاشات، الحفظ | أي أصل بعينه |
| **Studio UI** | `scripts/studio/` | العرض والتحرير واللمس | منطق تشغيل المشهد |
| **Scene Runtime** | `scripts/core/scene_runtime/` | تحويل البيانات إلى عمليات Godot | كيف تُبنى الواجهة |
| **Directors** | `scripts/core/{camera,audio,effects}/` | تخصصات سينمائية مستقلة | بعضها البعض (تتكلم عبر العقود) |
| **Contracts** | `scripts/core/{scene_document,event_system,validation,asset_registry,timeline,version}` | النموذج، الصيغة، التحقق، الزمن | Godot nodes (Timeline/Validator بلا nodes) |
| **Content** | `content/asset_packs/` | أصول البيانات | الكود |
| **Platform glue** | `scripts/platform/android/` | تكاملات أصلية عند الحاجة | منطق المشهد |

**قاعدة الاتجاه:** الطبقات الداخلية لا تستورد الطبقات الخارجية. `core/` لا يستورد `studio/` أبدًا.

---

## 3. تدفق التحميل والتشغيل

```
1. App._boot
     AssetRegistry.load_packs("res://content/asset_packs")
        └─ لكل pack.json: تحقق الإصدار، منع تكرار المعرّفات، حل التبعيات
     → ValidationReport (يُعرض في التشخيص، ويُسجَّل)

2. StudioScreen.load_document(doc)
     SceneRuntime.load_document(doc, registry)
        ├─ SceneValidator.validate(doc, registry) ──> إن فشل: لا بناء ولا تشغيل
        ├─ _rebuild_world(): لكل instance → MeshFactory.build(asset)
        ├─ _build_environment(): شمس، أرض، بيئة
        ├─ Timeline.configure(duration, events)
        └─ CameraDirector.set_base(settings.camera)

3. play()
     Timeline.play()
     كل إطار: Timeline.process(delta*1000)
        └─ event_fired → SceneRuntime._dispatch(event) → Directors
     الحركة/المقذوفات تُحسب من playhead_ms (لا مؤقتات)
```

---

## 4. العقود (Contracts)

| العقد | الملف | يستهلكه | قواعد التغيير |
|-------|-------|---------|----------------|
| `ValidationReport` | `core/validation/validation_report.gd` | كل مدقق + الاستوديو + الاختبارات | إضافة حقل = متوافق. تغيير `code` = يكسر الاختبارات |
| `EventSchema.TYPES` | `core/event_system/event_schema.gd` | `SceneValidator`, `SceneRuntime`, `check_contracts.py` | يتطلب تحديث 3 ملفات + اختبار |
| `SceneDocument` | `core/scene_document/` | Runtime, Store, Studio | `raw_extras` يحفظ المجهول |
| `AssetDefinition` | `core/asset_registry/asset_definition.gd` | MeshFactory, Directors, UI | أنواع الأصول قائمة مغلقة موثقة |
| `Timeline` | `core/timeline/timeline.gd` | Runtime, Studio, الاختبارات | `process(delta_ms)` يجب ألا يقرأ الساعة العالمية |
| `SceneRuntime` | `core/scene_runtime/scene_runtime.gd` | Studio, Diagnostics, التصدير | واجهة `play/pause/resume/stop/seek` ثابتة |

---

## 5. قرارات معمارية مضمّنة (وسببها)

| القرار | السبب |
|--------|-------|
| `Timeline.process(delta_ms)` تستقبل الزمن من الخارج | يجعلها قابلة للاختبار بلا `SceneTree` وبلا انتظار حقيقي |
| الحركة تُحسب من `playhead_ms` لا من `Tween` | `Tween` لا يعرف حالة المشهد ⇒ إيقاف/انتقال غير متزامن |
| `MeshFactory` هو المكان الوحيد لتحويل `representation` إلى مشهد Godot | يمنع `if asset_id == ...` في المحرك |
| المديرون `RefCounted` لا `Node` | لا يحتاجون شجرة؛ يسهل اختبارهم وتجميعهم |
| الشاشات تُبنى بالكود (لا `.tscn` مركّبة) | فرق Git مقروء، لا ملفات ثنائية، ملاءمة للعمل عبر وكلاء |
| `AssetRegistry` يقرأ `pack.json` وقت التشغيل | إضافة أصل = ملف بيانات، لا إعادة بناء للمحرك |
| `ProjectStore` يحفظ في `user://` | يبقى محفوظًا عبر تحديثات التطبيق، ويستطيع الترحيل |

---

## 6. ما ليس في هذه المعمارية (عن قصد)

- لا مكتبات خارجية/GDExtensions. المرحلة صفر–4 لا تحتاجها (الدستور م.5).
- لا ECS كامل: العنصر = node واحد + بيانات. يُعاد التقييم عند تجاوز ~200 عنصر متحرك.
- لا مشاهد `sub_viewport` متعددة للعرض المتوازي.
- لا نظام انتقالات شاشة منفذًا بعد (مسجل فقط).
- لا تصدير MP4 (المرحلة 5، خطة في `docs/VIDEO_EXPORT.md`).

---

## 7. حدود القابلية للاستخراج لاحقًا

كل وحدة تحت `scripts/core/` بلا اعتماد على مسارات UI، لذا يمكن ترحيلها إلى:
- إضافة Godot (GDExtension) — عند الحاجة لأداء أعلى في التصدير.
- مستودع فرعي مستقل — عند الحاجة لفريق منفصل.

الحد الوحيد المضمّن الآن: `MeshFactory` و`SceneRuntime` يلمسان `Node3D` مباشرة (طبيعة Godot).
