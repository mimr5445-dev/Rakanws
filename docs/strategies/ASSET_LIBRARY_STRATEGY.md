# استراتيجية مكتبة الأصول

**الغرض:** مكتبة تكبر بلا أن يصبح المشروع هشًا أو بطيئًا.
**المسؤولية:** وكيل المكتبة (`content/asset_packs/`).

## 1. المسار
```
pack.json (بيانات) → AssetRegistry (اكتشاف) → MeshFactory (تمثيل) → المشهد
```
إضافة أصل = بيانات + فهرس. لا كود.

## 2. قواعد التسمية
`<namespace>.<family>.<variant>` بحروف صغيرة، مثل `vehicle.tank.medium_01`.
- namespace: `vehicle|character|environment|map|prop|effect|sound|music|camera|transition`
- عند استبدال شكل: **نفس المعرّف**، `version` يزيد.
- عند تغيير سلوك كاسر: معرّف جديد `…_02`.

## 3. الحدود الآن
- 17 أصلًا فقط. لا جمع مئات الأصول قبل إثبات الأساس.
- لا أصول خارجية دون بطاقة `license` + `source` + فحص توافق.
- لا أصوات/صور بحجم كبير في Git؛ إن لزم، حزمة خارجية + checksum (المرحلة 6).

## 4. التوسّع
- حزم منطقية منفصلة (`core_fx`, `vehicles_heavy`, `environments_urban`).
- `AssetRegistry.load_packs(root)` يقبل أي جذر ⇒ حزم قابلة للتنزيل بلا تغيير محرك.
- كل حزمة تُذكر في `ASSET_INDEX.md` و`COMPONENT_INDEX.md` إن أضافت نوع تمثيل.

## 5. مقياس الصحة
`check_asset_refs.py` = 0 أخطاء، وكل صوت له ملف موجود، وكل نقطة ارتباط مستخدمة موجودة في الأصل.
