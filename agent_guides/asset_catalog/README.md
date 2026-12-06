# كتالوج الأصول (للوكلاء)

**الغرض:** جواب سريع للوكيل: «ماذا يمكنني استخدامه الآن؟»
**المصدر الرسمي:** `docs/indexes/ASSET_INDEX.md` (هذا الملف اختصار، لا يغني عنه).

## 1. القاعدة
لا تستخدم معرّفًا غير مذكور هناك. المدقق سيرفض المشهد، وهذا مقصود.

## 2. المتاح حاليًا (17 أصلًا)

**آليات:** `vehicle.tank.medium_01` (muzzle, turret) · `vehicle.tank.light_01` (muzzle, turret)

**شخصيات:** `character.soldier.rifleman_01` (right_hand, head) — حركات: idle_breathe, sprint

**بيئات:** `environment.stage.arena_01`

**عناصر:** `prop.crate.supply_01` · `prop.projectile.shell_01`

**مؤثرات:** `effect.muzzle.flash_01` · `effect.impact.armor_hit_01` · `effect.dust.smoke_01`

**أصوات:** `sound.cannon.fire_01` · `sound.impact.metal_hit_01` · `sound.engine.tank_idle_01`

**موسيقى:** `music.scene.tense_drive_01`

**لقطات كاميرا:** `camera.shot.establish_orbit` · `camera.shot.chase_low` · `camera.shot.impact_shake`

**انتقالات:** `transition.fade.black`

## 3. الأنواع المتاحة في النظام بلا أصول بعد
`map` · `animation` — يمكن إضافتها بمسار `ADD_ASSET.md`.

## 4. الأصول المعروفة في المشاهد
المشهد المرجعي `demo_scenarios/vertical_slice_01.json` يستخدم 14 أصلًا —
استخدمه كقالب بدل البدء من الصفر.

## 5. تنبيه جودة
كل الأشكال **بدائل مؤقتة** (صناديق/كبسولات). الأصوات مولّدة. لا تُعلن أنها نهائية.
