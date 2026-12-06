# SKILL: إضافة أصل إلى المكتبة

## 1. الاختصاص
إضافة أصل (آلية/شخصية/بيئة/عنصر/مؤثر/صوت/موسيقى/لقطة كاميرا/انتقال) إلى حزمة أصول، وتوثيقه وفهرسته.
**لا تفعل:** تعديل `MeshFactory` أو `SceneRuntime` لإضافة أصل (إلا لنوع تمثيل جديد كليًا، بمسار منفصل).

## 2. الملفات المسموح بها
- `content/asset_packs/<pack>/pack.json` (+ ملفات وسائط داخل نفس الحزمة)
- `docs/indexes/ASSET_INDEX.md`
- `docs/operations/CHANGELOG.md`
- `tests/scenarios/test_scenario_contracts.gd` (إضافة حالة إن أضفت نوع وسائط)

## 3. الملفات الممنوعة
- `scripts/core/**` (إلا بإجراء `ADD_EVENT_TYPE`-style موثق لنوع تمثيل جديد)
- `schemas/**` (إن احتجت حقلًا جديدًا: توقف واطلب ADR/تحديث مخطط)
- `docs/SCENE_FORMAT.md`

## 4. الخطوات
1. **اختر المعرّف** بنمط `<namespace>.<family>.<variant>` بحروف صغيرة
   (`vehicle.tank.heavy_02`, `character.soldier.sniper_01`, `effect.impact.spark_01`).
2. **اختر النوع** من القائمة المغلقة في `docs/ASSET_SYSTEM.md` §2.
3. **أضف الكتلة** في `pack.json` المناسب:
   ```json
   { "id": "vehicle.tank.heavy_02", "type": "vehicle", "display_name": "Heavy Tank 02",
     "version": "1.0.0", "engine_min_version": "0.1.0",
     "representation": { "kind": "box", "size": [3.0, 1.1, 4.8], "color": "#4a5a48" },
     "attachment_points": { "muzzle": [0, 1.5, 3.1], "turret": [0, 1.2, 0.1] },
     "capabilities": { "movable": true, "rotatable": true, "can_shoot": true },
     "animations": { "recoil": { "type": "recoil", "amount": 0.2 } },
     "properties": { "mass_kg": 48000, "max_speed_mps": 9.0 } }
   ```
4. **للصوت/الموسيقى:** ضع الملف داخل الحزمة (`core_fx/audio/…`) واضبط `media` بـ `res://…`.
   لا تضع ملفًا غير موجود.
5. **للأصول الخارجية:** أضف `license` و`source` وافحص التوافق (`DEPENDENCY_INDEX.md` §5).
6. **أضف صفًا في `docs/indexes/ASSET_INDEX.md`**.
7. إن كان الأصل يستخدمه مشهد تجريبي، أضفه للمشهد واختبره.

## 5. الاختبارات المطلوبة
```bash
python3 tools/validators/check_asset_refs.py    # يجب 0 خطأ
python3 tools/validators/validate_json.py
```
وإن أضفت أصلاً يستخدمه مشهد: شغّل مجموعة Godot أو انتظر CI.

## 6. معايير القبول
- [ ] المعرّف فريد في كل الحزم.
- [ ] النوع من القائمة المغلقة.
- [ ] `display_name` و`description` موجودان.
- [ ] كل `media` يشير إلى ملف موجود.
- [ ] `check_asset_refs.py` = «All asset references resolve».
- [ ] صف مضاف في `ASSET_INDEX.md`.
- [ ] الأصل يظهر في مكتبة الاستوديو (بعد البناء) — يُتحقق على الجهاز.

## 7. ماذا تترك للمراجع
- هل الأصل بديل مؤقت أم نهائي؟ (يجب أن يكون صريحًا.)
- ما الترخيص إن كان خارجيًا؟
- هل احتجت نوع تمثيل جديد؟ (إن نعم: هذا تغيير محرك، ليس مجرد أصل.)
