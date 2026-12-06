# نظام الكاميرا

**الغرض:** واجهة تصوير سينمائي واحدة بدل كتابة حركة كاميرا داخل كل سيناريو.
**المصدر:** `scripts/core/camera/camera_director.gd`، أصول `camera.shot.*` في `core_fx/pack.json`.
**المسؤولية:** أي نمط تصوير جديد = أصل جديد، لا كود جديد في السيناريو.

---

## 1. الأنماط الأساسية

| `mode` | السلوك | الاستخدام |
|--------|--------|-----------|
| `orbit` | دوران بطيء حول هدف على نصف قطر/ارتفاع ثابتين | لقطة تأسيسية |
| `follow` | يتبع الهدف مع تنعيم (`lerp`) وتخلف طبيعي | مطاردة |
| `fixed` | موقع ثابت من الإعدادات | لقطة مراقبة |
| `free` | لا تحرك تلقائي (الكاميرا تُدار بالكود/الحدث) | إعداد يدوي |

`settings.camera = { mode, target, fov }` تحدد الحالة الابتدائية.

---

## 2. اللقطات المسجلة (`camera_shot`)

اللقطة أصل بيانات:

```json
{ "id": "camera.shot.chase_low", "type": "camera_shot",
  "animations": { "run": {
      "mode": "follow", "type": "move", "duration_ms": 1200,
      "offset": [0.0, 1.6, 7.0], "fov": 62.0, "easing": "out" } } }
```

استخدامها في السيناريو:

```json
{ "id": "cut_to_chase", "type": "camera_shot", "time_ms": 1400,
  "target": "hero_tank",
  "params": { "shot": "camera.shot.chase_low", "target": "hero_tank", "duration_ms": 1400 } }
```

- `offset` نسبي إلى موضع الهدف ⇒ نفس اللقطة تعمل مع أي عنصر.
- `fov` اختياري لضبط العدسة (بصمة سينمائية).
- `type: "shake"` ينتج رجّة قصيرة (للارتطامات).

---

## 3. سلوك `play_shot`

1. يثبّت `mode` من اللقطة.
2. يحسب `_shot_from` = الموقع الحالي، و`_shot_to` = (موقع الهدف + `offset`).
3. يمزج بينهما بحسب `t = elapsed/duration` مع دالة تخفيف (`linear`/`in`/`out`/`smooth`).
4. `look_at` متدرّج من نظرة الحالية إلى نظرة الهدف ⇒ لا قطع مفاجئ.
5. عند `t ≥ 1` يعود للسلوك التلقائي للـ `mode`.

`duration_ms` في الحدث يتجاوز مدة اللقطة ⇒ يمكن تسريع/إبطاء نفس اللقطة بلا تعديل الأصل.

---

## 4. الرجّة (shake)

```gdscript
camera_director.shake(amount_meters, decay_seconds)
```
- تراكمية: `_shake_amount = max(current, new)`.
- تتحلل أسّيًا حتى الصفر.
- تُطبّق بعد حساب الموقع ⇒ لا تُفسد النمط الأساسي.

السيناريو التجريبي يستخدم `camera.shot.impact_shake` عند الإطلاق (`e_cam_shake`).
كما يستدعي `SceneRuntime._do_shoot` رجّة خفيفة عند الارتطام الفعلي.

---

## 5. ما هو مطلوب لاحقًا (مرتب)

| الميزة | لماذا الآن لا |
|--------|----------------|
| قطع/مزج بين لقطتين (cuts وdissolves) | يحتاج طبقة انتقالات (المرحلة 5) |
| مسار كاميرا حر (Bezier/spline) | يحتاج محرر مسارات لمسي |
| عمق ميداني حقيقي (DoF) | تكلفة GPU على الهاتف؛ يقاس بعد قياس الأساس |
| مثبت/اهتزاز يدوي (handheld) | يمكن تنفيذه كـ `preset` في أصل لقطة |
| كاميرات متعددة وتفعيل متزامن | يحتاج عقود `active_camera` في الصيغة |

---

## 6. اختبارات مرتبطة

- `tests/integration/test_runtime_playback.gd::test_playback_fires_every_event` (تشمل `camera_shot`).
- `check_asset_refs.py` يتحقق أن كل `camera.shot.*` مُشار إليه موجود.
- **ناقص حاليًا:** اختبار وحدة تحقق أن `CameraDirector.play_shot` يحرك الكاميرا مسافة معقولة.
  مسجّل كبند في `WORK_LOG.md` (لا ندّعي وجوده).
