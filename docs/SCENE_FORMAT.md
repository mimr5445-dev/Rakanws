# صيغة السيناريو — RakanWS Scene Format 1.0.0

**الغرض:** التعريف المعياري لملف المشهد. أي وكيل يكتب سيناريو أو يقرأ يأتي هنا أولًا.
**المصدر:** `schemas/scenarios/scene.schema.json` (البنية) + `scripts/core/event_system/event_schema.gd` (جدول الأوامر التنفيذي).
**المسؤولية:** `SceneValidator` يفرض هذه القواعد قبل التشغيل. `check_contracts.py` يمنع انحرافها.

> ثلاث نسخ من الحقيقة يجب أن تبقى متطابقة: هذا الملف، JSON Schema، وجدول `EventSchema`.
> CI يفشل إذا اختلفت. لا تُخترع صيغة رابعة.

---

## 1. المبدأ

السيناريو **بيانات**، لا كود. لا يوجد في الملف أي تعبير قابل للتنفيذ، ولا مسار ملف مباشر لعنصر،
ولا استدعاء دالة. كل شيء يُعبَّر عنه بمعرّف أصل + نوع أمر معروف + مدخلات مفحوصة.

```
ملف JSON  →  SceneDocument  →  SceneValidator  →  (رفض | SceneRuntime)
```

---

## 2. البنية العليا

```jsonc
{
  "schema_version": "1.0.0",      // إلزامي
  "scene_id": "demo_vertical_slice_01",
  "title": "نص للعرض",
  "description": "…",
  "duration_ms": 12000,           // إلزامي، > 0
  "engine_min_version": "0.1.0",  // اختياري: يمنع تشغيله على بناء أقدم
  "assets": { "asset.id": { "version": "1.0.0", "required": true } },
  "instances": [ … ],
  "events": [ … ],
  "settings": { "camera": {…}, "lighting": {…}, "environment": {…}, "export": {…} }
}
```

**قاعدة:** أي مفتاح أعلى غير معروف **يُحفظ ولا يُحذف** عند إعادة الحفظ (`raw_extras`)
حتى لا يدمّر محرر أقدم بياناتٍ كتبها محرر أحدث.

---

## 3. العناصر (`instances`)

| الحقل | النوع | إلزامي | ملاحظات |
|-------|------|--------|---------|
| `id` | string | ✔ | نمط `^[A-Za-z][A-Za-z0-9_.\-]*$`، فريد داخل المشهد |
| `asset` | string | ✔ | **معرّف أصل مسجل**، مثل `vehicle.tank.medium_01` — ليس مسار ملف |
| `name` | string | — | اسم للعرض في الاستوديو |
| `position` | [x,y,z] | — | أمتار، أصل العنصر في منتصف القاعدة عادةً |
| `rotation` | [yaw,pitch,roll] | — | **بالدرجات** |
| `scale` | number \| [x,y,z] | — | > 0 |
| `properties` | object | — | بيانات خاصة بالعنصر لا يفهمها المحرك |

---

## 4. جدول الأوامر (Event Types) — الحقيقة التنفيذية

كل حدث: `{ id, type, time_ms, target?, track?, depends_on?, params }`.

| type | الهدف | المدخلات الإلزامية | المدخلات الاختيارية | المعنى |
|------|-------|--------------------|---------------------|--------|
| `create_instance` | — | `asset`, `instance` | `position`, `rotation`, `scale`, `name` | إنشاء عنصر من المكتبة أثناء التشغيل |
| `move_to` | عنصر | `position`, `duration_ms` | `easing`, `face_direction` | انتقال موقعي متدرّج |
| `rotate_to` | عنصر | `rotation_deg`, `duration_ms` | `easing` | تدوير متدرّج بالدرجات |
| `play_animation` | عنصر | `animation` | `loop`, `speed` | تشغيل حركة معلنة في تعريف الأصل |
| `shoot` | عنصر | `attachment`, `speed_mps` | `projectile_asset`, `direction`, `target_instance`, `effect`, `sound`, `impact_effect` | إطلاق مقذوف من نقطة ارتباط |
| `spawn_effect` | — | `effect`, `position` | `duration_ms`, `scale`, `follow` | تشغيل مؤثر بصري مسجل |
| `play_sound` | — | `sound` | `volume_db`, `pitch`, `position` | تشغيل صوت/موسيقى مسجّل |
| `camera_shot` | أصل كاميرا | `shot` | `target`, `duration_ms`, `position`, `look_at` | قطع/تحريك الكاميرا بلقطة مسجلة |
| `set_state` | عنصر | `state` | `value`, `delay_ms` | تعيين راية حالة (غير تنفيذية) |
| `wait` | — | — | `duration_ms` | علامة تخطيط فقط؛ لا تعني انتظارًا ضمنيًا |
| `transition` | — | `transition` | `duration_ms`, `color` | انتقال شاشة |

**أنواع المدخلات:** `float`, `int`, `bool`, `string`, `vec3` ([x,y,z] أرقام), `color`, `array`, `dict`.

**قاعدة صارمة:** أي `type` غير موجود في هذا الجدول = **خطأ يرفض المشهد**. لا يوجد تنفيذ احتياطي.

### التبعيات (`depends_on`)
- تُطلق الأحداث المعلّقة **بعد** إطلاق كل توابعها، ولو كان وقتها قد حان.
- السلسلة تُحلّ داخل الإطار نفسه (a → b → c في نفس اللحظة).
- دورة = خطأ. اعتماد على حدث لاحق = تحذير.
- الأحداث المتزامنة (نفس `time_ms` بلا تبعية) تُطلق كلها = **التوازي المقصود**.

### قاعدة `target` حسب نوع الحدث

| نوع الحدث | `target` يعني | الهدف السردي يوضع في |
|-----------|----------------|------------------------|
| `camera_shot` | **معرّف أصل الكاميرا** (`camera.shot.…`) | `params.target` = معرّف العنصر |
| `move_to` / `rotate_to` / `play_animation` / `shoot` / `set_state` | **معرّف العنصر** | `params.*` |
| `shoot` (التصويب) | — | `params.target_instance` |
| `spawn_effect` / `play_sound` / `transition` / `wait` | لا شيء | `params.*` |

خطأ شائع: وضع معرّف العنصر في `target` لحدث `camera_shot`. المدقق يرفضه برمز
`EVENT_TARGET_IS_INSTANCE` (وليس برسالتين غامضتين).

### المسارات (`track`)
للتجميع في واجهة الخط الزمني فقط: `camera`, `motion`, `action`, `audio`, `effects`, `ui`.
قيمة أخرى مسموحة لكن تُنتج تحذيرًا.

---

## 5. التوقيت

- كل الأوقات بالمللي ثانية من بداية المشهد.
- `0 ≤ time_ms ≤ duration_ms`، وإلا خطأ.
- **مصدر الزمن الوحيد** هو `Timeline` (`playhead_ms`). لا مؤقتات مستقلة في أي مكوّن
  (انظر `TIMELINE_SYSTEM.md`). هذا ما يجعل الإيقاف والاستئناف والانتقال حتمية.

---

## 6. التحقق (SceneValidator) — القائمة الكاملة

| # | الفحص | رمز الخطأ |
|---|-------|-----------|
| 1 | وجود `schema_version` وتوافقه (نفس MAJOR، MINOR ≤) | `SCHEMA_VERSION_MISSING` / `SCHEMA_VERSION_UNSUPPORTED` |
| 2 | `engine_min_version` مقبول | `ENGINE_INCOMPATIBLE` |
| 3 | `scene_id` صالح وفريد | `SCENE_ID_MISSING` / `SCENE_ID_INVALID` |
| 4 | `duration_ms > 0` | `DURATION_INVALID` |
| 5 | معرّفات العناصر صالحة وفريدة | `INSTANCE_ID_*` |
| 6 | كل `asset` مسجل | `ASSET_NOT_REGISTERED` |
| 7 | كل نوع أمر معروف | `EVENT_TYPE_UNKNOWN` |
| 8 | المدخلات موجودة وبالنوع الصحيح | `EVENT_PARAM_MISSING` / `EVENT_PARAM_TYPE` |
| 9 | الهدف موجود | `EVENT_TARGET_MISSING` / `EVENT_TARGET_UNKNOWN` |
| 10 | التوقيت داخل المدة | `EVENT_TIME_NEGATIVE` / `EVENT_TIME_BEYOND_DURATION` |
| 11 | التبعيات موجودة، بلا دورة، بلا اعتماد ذاتي | `DEPENDENCY_*` |
| 12 | نقاط الارتباط والحركات معرّفة في الأصل | `ATTACHMENT_UNKNOWN` / `ANIMATION_UNKNOWN` |
| 13 | أنواع الأصول المرجعية صحيحة | `ASSET_TYPE_MISMATCH` |

**سلوك النظام عند الفشل:** لا تشغيل. عرض تقرير مفهوم (رمز + مسار + رسالة) في لوحة الخصائص.
هذا مطبق في `SceneRuntime.load_document` و`StudioScreen._on_scene_loaded`.

---

## 7. مثال أدنى صالح

```json
{
  "schema_version": "1.0.0",
  "scene_id": "minimal_example",
  "title": "Minimal",
  "duration_ms": 3000,
  "assets": { "vehicle.tank.medium_01": { "version": "1.0.0", "required": true } },
  "instances": [
    { "id": "tank", "asset": "vehicle.tank.medium_01", "position": [0, 0.45, 0] }
  ],
  "events": [
    { "id": "m1", "type": "move_to", "time_ms": 200, "target": "tank",
      "params": { "position": [0, 0.45, 6], "duration_ms": 1500 } }
  ],
  "settings": { "camera": { "mode": "follow", "target": "tank", "fov": 55 } }
}
```

---

## 8. إضافة نوع أمر جديد (الإجراء المعتمد)

1. أضف مدخلًا في `scripts/core/event_system/event_schema.gd` (`TYPES`).
2. أضف صفًا في الجدول أعلاه **وفي** `schemas/scenarios/scene.schema.json` (`$defs.event.properties.type.oneOf`).
3. أضف معالجًا في `SceneRuntime._dispatch`.
4. أضف اختبار وحدة في `tests/unit/test_scene_validator.gd` (حالة صالحة + حالة مرفوضة).
5. شغّل `python3 tools/validators/check_contracts.py` — يجب أن يمر.
6. سجّل في `docs/operations/CHANGELOG.md`. إن كان التغيير غير متوافق، ارفع `SCENE_SCHEMA_VERSION` وأضف أداة ترحيل.

---

## 9. حدود معروفة في 1.0.0

- الأحداث المبنية على الزمن لا تُعاد بناؤها عند `seek` إلى منتصف حركة؛ يُعاد العنصر إلى موقعه في المستند
  (سلوك صادق ومقصود، موثق في `ERROR_LOG.md` كقيد لا كعيب مخفي).
- `wait` لا يوقف الأحداث التالية تلقائيًا؛ استخدم `depends_on`.
- `transitions` تُسجّل فقط؛ تنفيذها البصري مسؤولية طبقة الواجهة/التصدير.
