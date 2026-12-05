# SKILL: إضافة نوع حدث للسيناريو

## 1. الاختصاص
إضافة أمر جديد يمكن للسيناريو استخدامه (مثل `move_to`)، مع الحفاظ على تطابق العقد في أربعة أماكن.
**لا تفعل:** إضافة نوع حدث في الكود فقط، أو تنفيذ أمر "مؤقت" غير موثق.

## 2. الملفات المسموح بها (الأربعة إلزامية)
- `scripts/core/event_system/event_schema.gd`
- `schemas/scenarios/scene.schema.json`
- `docs/SCENE_FORMAT.md` (§4 جدول الأوامر)
- `scripts/core/scene_runtime/scene_runtime.gd` (`_dispatch`)
- `tests/unit/test_scene_validator.gd` (حالتان على الأقل)
- `docs/operations/CHANGELOG.md`, `docs/indexes/COMPONENT_INDEX.md`

## 3. الملفات الممنوعة
- `scripts/core/timeline/timeline.gd` (لا تغيّر الزمن لنوع حدث)
- `docs/PROJECT_CONSTITUTION.md`, `docs/adr/**`
- أي ملف في `scripts/studio/` (الواجهة تتعلم النوع تلقائيًا من الجدول)

## 4. الخطوات
1. **عرّف المدخلات:** اسم النوع، الهدف (`instance`/`none`/`asset`)، الحقول الإلزامية والاختيارية وأنواعها.
2. **أضف في `event_schema.gd`** داخل `TYPES`:
   ```gdscript
   "my_event": {
       "required": {"value": "float"},
       "optional": {"easing": "string"},
       "target": "instance",
       "doc": "…",
   },
   ```
3. **أضف في `scene.schema.json`** داخل `$defs.event.properties.type.oneOf`: `{ "const": "my_event" }`.
4. **أضف صفًا في `docs/SCENE_FORMAT.md` §4** بنفس الأعمدة.
5. **أضف معالجًا في `SceneRuntime._dispatch`** (`match event.type`). لا تنفّذ نصًا ولا تحمّل مسارًا من JSON.
6. **أضف اختبارين:**
   - حالة صالحة تمر: `test_valid_minimal_scene_passes`-style.
   - حالة مرفوضة: `assert_has_error(report, "EVENT_PARAM_TYPE", …)`.

## 5. الاختبارات المطلوبة
```bash
python3 tools/validators/check_contracts.py     # 11 → N متطابق في 3 مواضع
godot --headless --path . --script tests/run_tests.gd
```
إن كنت تغيّر سلوكًا كاسرًا: ارفع `SCENE_SCHEMA_VERSION` في `version.gd` + حدّث `$id` في المخطط.

## 6. معايير القبول
- [ ] `check_contracts.py` = «Contracts agree» بعدد الأنواع الجديد في المواضع الثلاثة.
- [ ] اختبار صالح واختبار مرفوض يمران.
- [ ] المعالج يعمل بلا استثناء على مشهد تجريبي حقيقي.
- [ ] لا نوع يُنفَّذ بلا مدخل في الجدول (التحقق أولًا).
- [ ] الوثيقة تحدثت، والفهرس حُدّث.

## 7. ماذا تترك للمراجع
- هل النوع الجديد يحتاج قياس أداء؟ (اذكره.)
- هل يكسر مشاهد قائمة؟ (إن نعم، الترقية إلزامية وموثقة.)
- أين استُخدم فعليًا في مشهد تجريبي؟
