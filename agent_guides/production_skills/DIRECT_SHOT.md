# SKILL: إخراج لقطة (تأسيسية/مطاردة/ارتطام)

## 1. الاختصاص
اختيار أو إضافة لقطة كاميرا مسجلة وربطها بحدث `camera_shot` في مشهد، بمدة وهدف مناسبين.
**لا تفعل:** كتابة رياضيات كاميرا داخل السيناريو، أو تشغيل `Tween` مستقل للكاميرا.

## 2. الملفات المسموح بها
- `content/asset_packs/core_fx/pack.json` (إضافة لقطة `camera.shot.*`)
- `demo_scenarios/*.json` (استخدام اللقطة)
- `docs/indexes/ASSET_INDEX.md`

## 3. الملفات الممنوعة
- `scripts/core/camera/camera_director.gd` — إلا لنمط يحتاج رياضيات جديدة، مع اختبار مسار
- `docs/SCENE_FORMAT.md` (نوع `camera_shot` قائم)

## 4. الخطوات
1. **اختر النمط:** `orbit` (تأسيسية)، `follow` (مطاردة)، `fixed` (رقابة)، + `shake` للارتطام.
2. **إن كانت اللقطة موجودة**، استخدمها:
   ```json
   { "id": "cut_chase", "type": "camera_shot", "time_ms": 1400, "track": "camera",
     "target": "hero_tank",
     "params": { "shot": "camera.shot.chase_low", "target": "hero_tank", "duration_ms": 1400 } }
   ```
3. **إن كانت جديدة**، أضف أصلًا:
   ```json
   { "id": "camera.shot.crane_up", "type": "camera_shot",
     "animations": { "run": { "mode": "orbit", "type": "move",
        "duration_ms": 2200, "offset": [-6, 7, 10], "fov": 45, "easing": "out" } } }
   ```
4. **اضبط `fov`** كجزء من هوية اللقطة (45–52 تأسيسية، 60–65 مطاردة).
5. **لا تكرر اللقطة** في نفس الثانية بلا سبب؛ استخدم `depends_on` للترتيب.
6. **فهرس** في `ASSET_INDEX.md`.
7. **تحقق:** `python3 tools/validators/check_asset_refs.py`.

## 5. الاختبارات المطلوبة
- `check_asset_refs.py` = 0 أخطاء (كل `camera.shot.*` مُشار إليه موجود).
- تشغيل المشهد في CI (حدث `camera_shot` يُنفَّذ بلا استثناء).

## 6. معايير القبول
- [ ] اللقطة أصل مسجل (لا نمط مخترع في السيناريو).
- [ ] `duration_ms` في الحدث لا يتجاوز مدة اللقطة المعلنة بلا سبب.
- [ ] الهدف مضبوط (على ماذا تنظر الكاميرا).
- [ ] لا قطع مفاجئ بلا داعٍ درامي.
- [ ] مفهرسة في `ASSET_INDEX.md`.

## 7. ماذا تترك للمراجع
- لماذا هذه اللقطة في هذه اللحظة (سطر إخراجي).
- هل احتجت نمطًا جديدًا؟ (إن نعم: هذا تغيير في `CameraDirector` ويحتاج اختبار مسار — بند مفتوح O4.)
