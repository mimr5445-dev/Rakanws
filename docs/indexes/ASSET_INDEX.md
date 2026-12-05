# فهرس الأصول

**الغرض:** قائمة كل أصل مسجل، معرّفه الثابت، ونقاط ارتباطه، وأين يُستخدم.
**يفحصه:** `tools/validators/check_asset_refs.py`.
**المسؤولية:** كل أصل جديد يُضاف هنا في نفس الالتزام.

> **تنبيه:** كل الأصول أدناه **أشكال أولية إجرائية** (بدائل مؤقتة). المعرّفات نهائية، الرسوميات لا.
> استبدال الشكل الحقيقي لاحقًا يتم عبر `representation.kind = "mesh"` مع **نفس المعرّف**.

---

## الحزمة `core_vehicles` — آليات

| المعرّف | الاسم | نقاط الارتباط | حركات | القدرات | يُستخدم في |
|---------|-------|----------------|-------|---------|-------------|
| `vehicle.tank.medium_01` | Medium Tank 01 | `muzzle` (0, 1.35, 2.9) · `turret` (0, 1.1, 0.1) · `engine_exhaust` (0, 0.6, −2.2) | `recoil`, `idle_rumble` | movable, rotatable, can_shoot, has_turret | `vertical_slice_01` (hero_tank) |
| `vehicle.tank.light_01` | Light Recon Vehicle | `muzzle` · `turret` | `recoil` | movable, rotatable, can_shoot | لم يُستخدم بعد |

## الحزمة `core_world` — بيئة وشخصيات وعناصر

| المعرّف | النوع | الاسم | نقاط الارتباط | حركات | يُستخدم في |
|---------|-------|-------|----------------|-------|-------------|
| `environment.stage.arena_01` | environment | Training Arena | — | — | `vertical_slice_01` (arena) |
| `character.soldier.rifleman_01` | character | Rifleman 01 | `right_hand` (0.32,1.15,0.1) · `head` (0,1.72,0) | `idle_breathe`, `sprint` | `vertical_slice_01` (spotter) |
| `prop.crate.supply_01` | prop | Supply Crate | — | — | `vertical_slice_01` (target_crate) |
| `prop.projectile.shell_01` | prop | Tank Shell | — | — | `vertical_slice_01` (projectile_asset) |

## الحزمة `core_fx` — مؤثرات وصوت وكاميرا وانتقال

| المعرّف | النوع | الاسم | الخصائص الرئيسية | يُستخدم في |
|---------|-------|-------|-------------------|-------------|
| `effect.muzzle.flash_01` | effect | Muzzle Flash | preset=muzzle, 180ms | `e_fire_main_gun` |
| `effect.impact.armor_hit_01` | effect | Armor Impact | preset=explosion, 700ms | `e_shell_impact` |
| `effect.dust.smoke_01` | effect | Dust Cloud | preset=smoke, 1400ms | `e_dust_kickup` |
| `sound.cannon.fire_01` | sound | Cannon Fire | media=`…/cannon_fire.wav`, 700ms | `e_fire_main_gun` |
| `sound.impact.metal_hit_01` | sound | Metal Impact | media=`…/metal_hit.wav`, 400ms | `e_impact_sound` |
| `sound.engine.tank_idle_01` | sound | Tank Idle Rumble | media=`…/tank_idle.wav`, loop | `e_engine_start` |
| `music.scene.tense_drive_01` | music | Tense Drive | media=`…/tense_drive.wav`, 96bpm | `e_music_bed` |
| `camera.shot.establish_orbit` | camera_shot | Establishing Orbit | orbit, offset(−4,4.5,9), fov 52 | `e_cam_establish`, `e_cam_settle` |
| `camera.shot.chase_low` | camera_shot | Low Chase | follow, offset(0,1.6,7), fov 62 | `e_cam_chase` |
| `camera.shot.impact_shake` | camera_shot | Impact Shake | shake, amount 0.09 | `e_cam_shake` |
| `transition.fade.black` | transition | Fade to Black | fade, 600ms | `e_fade_out` |

---

## إحصاءات

| المقياس | القيمة |
|---------|--------|
| الحزم | 3 |
| الأصول | 17 |
| الأنواع المستخدمة | 8 من 11 (`map`, `animation` غير مستخدمة بعد) |
| أصول بملفات وسائط | 4 (صوت/موسيقى) |
| أصول مستخدمة في المشهد التجريبي | 14 من 17 |

## الأصول غير المستخدمة (مرشحة للاستخدام)

- `vehicle.tank.light_01` — مناسب لمشهد دورية/استطلاع.
- `transition.fade.black` مستخدم؛ لا توجد أنواع انتقال أخرى بعد.
- الأنواع `map` و`animation` معرّفة في النظام ولم تُضف لها أصول بعد.

## إضافة أصل جديد — تذكير سريع

1. أضف الكتلة في `content/asset_packs/<pack>/pack.json`.
2. أضف صفًا **هنا**.
3. أضف صفًا في `docs/indexes/DEPENDENCY_INDEX.md` إن كان له ملف وسائط/ترخيص خارجي.
4. شغّل `python3 tools/validators/check_asset_refs.py`.
5. التفاصيل الكاملة: `docs/ASSET_SYSTEM.md` §4 و`agent_guides/development_skills/ADD_ASSET.md`.
