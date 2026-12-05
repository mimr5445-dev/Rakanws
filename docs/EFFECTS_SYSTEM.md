# نظام المؤثرات البصرية

**الغرض:** تشغيل مؤثرات بمعرّفات معتمدة، مربوطة بأحداث ومواقع واتجاهات ومدة.
**المصدر:** `scripts/core/effects/effects_director.gd`، أصول `effect.*` في `core_fx/pack.json`.
**المسؤولية:** المؤثر = أصل. الإضافة لا تلمس قلب المحرك.

---

## 1. العقد

```gdscript
effects.setup(root: Node, registry: AssetRegistry)
effects.spawn(asset_id, position: Vector3, opts := {}) -> Node3D | null
effects.update(delta)     # يُدار من Runtime بالتوازي مع الزمن
effects.clear()           # عند stop/seek
effects.live_count()
```

`opts`: `{ "duration_ms": int, "scale": float }` تتجاوز قيم الأصل.

---

## 2. الأنماط (presets)

| preset | الشكل | الاستخدام |
|--------|-------|-----------|
| `muzzle` | كرة صغيرة مشتعلة + `OmniLight3D` | انطلاق الرصاصة |
| `explosion` | 10 شظايا (boxes) + وميض + ضوء قوي | ارتطام/انفجار |
| `smoke` | 6 كرات نصف شفافة متحركة دورانيًا | غبار الحركة |
| `flash` | كرة مشتعلة + ضوء | الافتراضي |

كل الأنماط لا تعتمد على جسيمات GPU (GPUParticles3D) حاليًا — اختيار مقصود:
تقليل مخاطر توافق على أجهزة Android المتوسطة في المرحلة الأولى. البديل مسجّل لاحقًا.

---

## 3. الربط بالأحداث

```json
{ "id": "fx_muzzle", "type": "spawn_effect", "time_ms": 5600,
  "params": { "effect": "effect.muzzle.flash_01", "position": [0, 1.35, 2.9],
              "duration_ms": 220, "scale": 0.8 } }
```

- `follow`: معرّف عنصر ⇒ يُستخدم موضعه الحالي بدل `position`.
- حدث `shoot` يمكنه تشغيل `effect` (وميض فوهة) و`impact_effect` (عند السقوط/الارتطام)
  ⇒ المؤثر موصول بالفيزياء لا بالتوقيت فقط.

---

## 4. دورة الحياة

- كل مؤثر له `ttl` (من الأصل أو `opts`).
- `update(delta)` يزيد العمر، يكبّر الحجم تدريجيًا، يدوّر `smoke`، ويُحرّر عند الانتهاء.
- `clear()` يُحرّر فورًا (يُستدعى من `SceneRuntime._reset_live_state`).

---

## 5. الاختبارات

- `test_shoot_spawns_a_projectile` يثبت إطلاق المقذوف (ويمر عبر مسار المؤثر).
- `check_asset_refs.py` يتحقق من وجود كل `effect` مذكور في السيناريو وصحة نوعه.
- **ناقص:** اختبار وحدة يثبت أن `spawn` ينتج node ثم يختفي بعد `ttl`. مسجّل في `WORK_LOG.md`.

---

## 6. التصدير

المؤثرات لا يمكن تسجيلها بدقة إلا بإطارات ثابتة (بلا تضييع إطارات) — لذلك
مسار التصدير يجب أن يستخدم خطوة زمنية ثابتة، وإلا اختلفت النتيجة عن المعاينة.
هذا مُلزم في `VIDEO_EXPORT.md`.

---

## 7. المطلوب لاحقًا

1. `GPUParticles3D` لأصول ذات `representation` جزيئي حقيقي (بعد قياس الأداء).
2. مؤثرات موضعية الاتجاه (cone/beam) وأثر (trail) للمقذوفات.
3. `properties.blend` (additive/premultiplied) لشكل أدق.
4. مؤثرات مرتبطة بنقاط ارتباط (`follow_attachment`) بدل تمركز على موضع العنصر.
5. مكتبة مؤثرات أكبر (دخان، غبار مدرّع، شرر، حطام) في حزمة منفصلة `packs/fx_heavy`.
