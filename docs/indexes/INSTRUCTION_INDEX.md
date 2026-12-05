# فهرس التعليمات

**الغرض:** أين التعليمات الملزمة، ومتى تُستخدم، وما هو إجراءها.
**المسؤولية:** عند إضافة تعليم جديد، أضفه هنا. التعليم المكرر أو المتعارض ممنوع.

---

| # | التعليم | الملف | متى تستخدمه | إجراءه | الاختبار |
|---|---------|-------|-------------|--------|----------|
| I-01 | دخول الوكيل | `AGENTS.md` | أول لحظة في المشروع | اقرأ 8 مراجع ثم اكتب بيان النطاق | ضمنيًا: `check_docs_index.py` |
| I-02 | إضافة نوع حدث جديد | `docs/SCENE_FORMAT.md` §8 | عند حاجة أمر سيناريو جديد | 6 خطوات: schema + doc + code + test + مدقق + changelog | `check_contracts.py` + `test_scene_validator` |
| I-03 | إضافة أصل | `docs/ASSET_SYSTEM.md` §4 | شخصية/آلية/بيئة/مؤثر/صوت/كاميرا | ملف الحزمة + `ASSET_INDEX.md` + مدقق | `check_asset_refs.py` |
| I-04 | بناء APK | `docs/ANDROID_BUILD.md` §2 | عند الحاجة لنسخة على الهاتف | Actions → CI → Artifact | بناء أخضر + `BUILD_INFO.txt` |
| I-05 | كتابة اختبار | `docs/TESTING_STRATEGY.md` §6 | أي تعديل في `core/` | ملف `test_*.gd` + `assert_*` | `run_tests.gd` |
| I-06 | تسليم عمل | `docs/operations/HANDOFF_TEMPLATE.md` | نهاية كل مهمة | املأ كل الحقول | — |
| I-07 | إصلاح عطل | `docs/AGENT_PROTOCOL.md` §5 | عند فشل شيء | عزل → تسجيل → إصلاح → اختبار | `ERROR_LOG.md` محدّث |
| I-08 | تعديل عقد مشترك | `docs/CONTRIBUTION_RULES.md` §3 | تغيير `EventSchema`/`SceneDocument`/الصيغة | تغيير مرافق + اختبار تكامل | `check_contracts.py` + تكامل |
| I-09 | إضافة مهارة وكيل | `agent_guides/development_skills/SKILL_AUTHORING.md` | عند تكرار إجراء | مهارة + فهرس + حدّ صلاحيات | `SKILL_REVIEW.md` |
| I-10 | تصدير فيديو (مستقبلي) | `docs/VIDEO_EXPORT.md` | المرحلة 5 | ابدأ بالمسار B في CI | إثبات 6 بنود قبل الإعلان |

---

## ترتيب الاستخدام الموصى به للمهمة النموذجية

```
AGENTS.md
  → PROJECT_CONSTITUTION.md
  → MASTER_INDEX.md
  → WORK_LOG.md (الحالة + بنود مفتوحة)
  → استراتيجية القسم
  → COMPONENT_INDEX.md (العقود)
  → التعليم المحدد (I-02 / I-03 / …)
  → تنفيذ + اختبار
  → HANDOFF_TEMPLATE.md
```

## تعليمات ممنوعة (لا تُضاف)

- «أعد بناء المشروع من الصفر عند أي مشكلة».
- «غيّر المحرك إذا تعطّل شيء».
- «أضف مكتبة X لحل مشكلة صغيرة».
- أي تعليم يتعارض مع `PROJECT_CONSTITUTION.md` — الدستور أعلى دائمًا.
