# نظام الأصول والمكتبات

**الغرض:** كيف يُعرَّف أصل، كيف يُسجّل، وكيف يُستهلك دون لمس قلب المحرك.
**المصدر:** `scripts/core/asset_registry/`، `content/asset_packs/`، `schemas/assets/pack.schema.json`.
**المسؤولية:** كل إضافة أصل تمر من هنا. لا أصل خارج السجل (دستور م.2).

---

## 1. المبدأ

```
content/asset_packs/<pack_id>/pack.json     ← البيانات (المصدر الوحيد للحقيقة)
        │
        ▼  AssetRegistry.load_packs()
AssetDefinition (في الذاكرة)  ← id, type, representation, attachments, animations…
        │
        ├── SceneValidator   (هل المعرّف موجود؟ هل النوع صحيح؟ هل نقطة الارتباط معرّفة؟)
        ├── MeshFactory      (representation → Node3D)
        └── Studio Library   (قائمة قابلة للتصفح بالأنواع)
```

السيناريو يذكر `"asset": "vehicle.tank.medium_01"` فقط. **لا مسارات ملفات في المشاهد.**

---

## 2. تعريف الأصل — الحقول

| الحقل | إلزامي | الغرض |
|-------|--------|-------|
| `id` | ✔ | معرّف ثابت بنمط `namespace.name[.variant]` — هو العقد مع كل السيناريوهات |
| `type` | ✔ | `character`/`vehicle`/`prop`/`environment`/`map`/`animation`/`effect`/`sound`/`music`/`camera_shot`/`transition` |
| `display_name` | — | يظهر في مكتبة الاستوديو (الغياب = تحذير) |
| `description` | — | نص للوكلاء والبشر |
| `version` | — | إصدار الأصل |
| `engine_min_version` | — | أقل نسخة تطبيق تدعم الأصل |
| `representation` | — | كيف يُرسم: `kind` ∈ box/capsule/cylinder/sphere/plane/mesh |
| `attachment_points` | — | `{ "muzzle": [x,y,z] }` في فضاء الأصل (أمتار) |
| `capabilities` | — | `movable`, `can_shoot`, `has_turret` … |
| `animations` | — | `{ "recoil": { "type": "recoil", "amount": 0.18 } }` |
| `properties` | — | كتلة/سرعة/لون/إعداد مؤثر… |
| `dependencies` | — | معرّفات يجب توفرها |
| `media` | — | مسار `res://` للصوت (إلزامي للـ sound/music المسموع) |
| `license` / `source` | — | الترخيص والمصدر (إلزامي عند الأصول الخارجية) |

---

## 3. أنواع التمثيل المدعومة (MeshFactory)

| kind | المعاملات | ملاحظة |
|------|-----------|--------|
| `box` | `size [x,y,z]`, `color`, `roughness`, `metallic` | الافتراضي |
| `capsule` | `radius`, `height`, `color` | شخصيات |
| `cylinder` | `radius`, `height`, `color` | أعمدة/عجلات |
| `sphere` | `radius`, `color` | مقذوفات |
| `plane` | `size [x,z]`, `color` | أرضيات |
| `mesh` | `path` (glb/tscn) | **للأصول الفنية الحقيقية لاحقًا** |

إضافة نوع تمثيل = تعديل `MeshFactory` + ADR مصغّر + اختبار. **لا** يُضاف في سكربت مشهد.

---

## 4. مسارات الإضافة (الإجراءات المكتوبة)

كل مسار ينتهي بتشغيل `python3 tools/validators/check_asset_refs.py` واختبارات Godot.

### 4.1 آلية / مركبة
1. اختر معرّفًا: `vehicle.<family>.<variant>` مثل `vehicle.tank.heavy_02`.
2. أضف كتلة الأصل في `content/asset_packs/core_vehicles/pack.json`.
3. حدد `representation` (أو `mesh` مع مسار لاحقًا)، `attachment_points` (`muzzle`, `turret`)،
   `animations` (`recoil`)، `properties` (`mass_kg`, `max_speed_mps`).
4. أضف صفًا في `docs/indexes/ASSET_INDEX.md`.
5. شغّل `check_asset_refs.py` + `godot --headless --script tests/run_tests.gd`.

### 4.2 شخصية
نفس الخطوات في `core_world/pack.json`، `type: character`، نقاط `right_hand`, `head`،
حركات `idle_breathe`, `sprint`.

### 4.3 بيئة / خريطة
`type: environment` أو `map`، `representation.kind: plane` مؤقتًا، خصائص `ground`, `fog_density`.
عند إضافة بيئة حقيقية استخدم `kind: mesh` مع `res://resources/…glb` وحدّث `ASSET_INDEX.md`.

### 4.4 حركة (animation)
الحركات تُعلن **داخل تعريف الأصل** (لأنها مرتبطة بهندسته) أو كأصل `animation` عند إعادة استخدامها.
الأنواع المدعومة تنفيذيًا: `recoil`, `bob`, `spin` (في `SceneRuntime._play_animation`).

### 4.5 مؤثر
`type: effect`، `properties.preset` ∈ `flash`/`explosion`/`muzzle`/`smoke`، `duration_ms`, `color`.
إضافة preset جديد = تعديل `EffectsDirector._build_preset` + توثيق.

### 4.6 صوت / موسيقى
`type: sound` أو `music` + `media` مسار `res://` موجود فعليًا + `properties.duration_ms`.
الأصول المؤقتة الحالية مُولَّدة بـ `tools/asset_importers/generate_placeholder_audio.py`
(ليست صوتًا نهائيًا — انظر `AUDIO_SYSTEM.md`).

### 4.7 حركة كاميرا
`type: camera_shot`، `animations.run` بحقول `mode` (`orbit`/`follow`/`fixed`/`free`)،
`type` (`move`/`shake`)، `offset`, `fov`, `duration_ms`, `easing`.
الاستخدام في السيناريو: حدث `camera_shot` بـ `params.shot = "<id>"`.

### 4.8 انتقال
`type: transition`، `properties.kind` (`fade`)، `color`, `duration_ms`. التنفيذ البصري مسؤولية الواجهة/التصدير.

---

## 5. حزم الأصول (Asset Packs)

- كل مجلد `content/asset_packs/<pack_id>/` يحتوي `pack.json` واحد.
- `AssetRegistry` يكتشف كل الحزم تلقائيًا بترتيب حتمي (فرز `pack_id` ثم `id`).
- **فصل منطقي عن المحرك:** يمكن حذف حزمة أو إضافتها دون تغيير أي كود.
- **التعارض:** معرّف مكرر بين حزمتين = خطأ يمنع التحميل (لا "الأخير يفوز").
- الحزم الحالية: `core_vehicles`, `core_world`, `core_fx`.

**الخطة المستقبلية (مرحلة 6):** حزم قابلة للتنزيل (`.rws-pack` = zip + manifest + توقيع checksum)
تُحمَّل من `user://packs/`. `AssetRegistry.load_packs` يقبل أي جذر، لذا التوسّع لا يكسر شيئًا.

---

## 6. قواعد الإصدار والترحيل

- تغيير حقل غير متوافق في أصل = إصدار جديد للمعرّف (`…_02`) **أو** رفع `version` مع ترحيل في المشاهد.
- إعادة تسمية معرّف = تغيير كاسر. يجب: بحث في كل `demo_scenarios/`، تحديث `ASSET_INDEX.md`،
  وتسجيله في `CHANGELOG.md` كـ BREAKING.
- `engine_min_version` يمنع تشغيل أصل على بناء أقدم.

---

## 7. القيد الحالي (صريح)

الأصول الحالية **أشكال أولية ملوّنة** (صناديق/كبسولات) وليست رسوميات نهائية.
الهدف إثبات أن *طريقة الاستخدام* هي نفسها التي ستستخدمها المكتبات الاحترافية:
معرّف ثابت → attachment points → الحركات → المؤثرات → الصوت، كلها عبر السلسلة نفسها.
