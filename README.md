# RakanWS — استوديو سينمائي تفاعلي لـ Android

> **الحالة: دفعة تأسيسية (v0.1.0).** نواة المحرك والاستوديو الأولي والمشهد التجريبي وخط البناء مكتوبة.
> لم يُثبت بعد التثبيت على جهاز حقيقي ولا تصدير الفيديو. اقرأ «الحالة الحقيقية» أدناه قبل أي توقّع.

---

## ما هو؟

استوديو لإنتاج مشاهد سينمائية 2D/3D على الهاتف: تُؤلف المشهد ببيانات (JSON) أو بتحرير يدوي،
ثم تشغّله وتحرّره وتصدّره. مبني على محرك رسوميات حقيقي (Godot 4.7.2 + GDScript، Mobile renderer)
لا على واجهة ويب مغلّفة.

**ثلاث منظومات:**
1. **محرك الاستوديو** — عرض، خط زمني، كاميرا، صوت، مؤثرات، تشغيل سيناريو.
2. **مكتبات الأصول** — أصول بمعرّفات ثابتة، تُضاف بلا تغيير المحرك.
3. **منظومة الوكلاء** — دستور، عقود، فهارس، مهارات، بروتوكول تسليم (لأن صاحب المشروع يعمل من هاتف).

**ليس:** تطبيق توليد فيديو، ولا لعبة استراتيجية، ولا محرر مونتاج.

---

## ابدأ من هنا

| إذا كنت | اقرأ |
|---------|------|
| وكيل تطوير جديد | **`AGENTS.md`** ← إلزامي، ثم `docs/PROJECT_CONSTITUTION.md` |
| تريد تشغيل التطبيق على هاتفك | [`docs/ANDROID_BUILD.md`](docs/ANDROID_BUILD.md) §2 |
| تريد فهم الصيغة | [`docs/SCENE_FORMAT.md`](docs/SCENE_FORMAT.md) |
| تريد فهم المعمارية | [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) + [`docs/SYSTEM_MAP.md`](docs/SYSTEM_MAP.md) |
| تريد حالة المشروع | [`docs/operations/WORK_LOG.md`](docs/operations/WORK_LOG.md) |
| تريد خريطة كل ملف | [`docs/indexes/MASTER_INDEX.md`](docs/indexes/MASTER_INDEX.md) |

---

## الحصول على APK (بدون حاسب)

**رابط مباشر — يُفتح على الهاتف ويبدأ التنزيل فورًا (بلا تسجيل دخول):**

<https://github.com/mimr5445-dev/Rakanws/releases/download/rws-debug/RakanWS-debug.apk>

يُستبدل هذا الملف تلقائيًا مع كل بناء ناجح، ويزيد `versionCode` معه
(`100 + رقم التشغيل`) كي يقبل أندرويد التثبيت فوق النسخة السابقة.

ثم: اضغط الملف → اسمح بالتثبيت من هذا المصدر → افتح RakanWS.

**بديل (سجل الأرتيفاكت):** تبويب **Actions** → آخر تشغيل **CI** →
**Artifacts → `RakanWS-debug-apk`** (ملف zip يحتاج فكّ ضغط).

> التطبيق: `studio.rakan.ws` · Android 7.0+ (minSdk 24) · arm64-v8a · حجم فعلي ~28 MB مضغوط (76 MB لملف المحرك داخله).

---

## التشغيل محليًا (لمن يملك بيئة سطح مكتب)

```bash
bash tools/build/install_godot.sh                 # Godot 4.7.2 → /usr/local/bin/godot
godot --headless --path . --import                # استيراد + كاش .godot
godot --headless --path . --script tests/run_tests.gd   # 87 اختبارًا
```

الفحوص الثابتة (بلا Godot، ثوانٍ):
```bash
python3 tools/validators/validate_json.py
python3 tools/validators/check_asset_refs.py
python3 tools/validators/check_contracts.py
python3 tools/validators/check_docs_index.py
```

---

## بنية المشروع (مختصرة)

```
AGENTS.md              بروتوكول الوكلاء (ابدأ هنا)
project.godot          إعدادات Godot 4.7.2 · Mobile renderer
export_presets.cfg     تصدير Android (debug/release)
scripts/core/          المحرك: registry · document · schema · validator · timeline · runtime · directors
scripts/studio/        الاستوديو اللمسي
scripts/app/           الغلاف · الحفظ · التشخيص
content/asset_packs/   3 حزم · 17 أصلًا (بيانات)
demo_scenarios/        vertical_slice_01.json (20 حدثًا)
schemas/               عقود JSON (مشهد + حزمة)
tests/                 87 حالة في 6 ملفات
docs/                  الدستور · المعمارية · الأنظمة · السجلات · الفهارس · الاستراتيجيات
agent_guides/          مهارات الإنتاج والتطوير
.github/workflows/     CI: static → godot-tests → APK
```

---

## كيف تعمل المعمارية (ملخص)

```
JSON → SceneDocument → SceneValidator → SceneRuntime → {Timeline, الكاميرا, الصوت, المؤثرات}
                (رفض صادق عند الخطأ)      (الزمن الوحيد)
```

- **بيانات لا كود:** 11 نوع أمر في جدول مغلق (`EventSchema`).
- **زمن واحد:** الحركة تُحسب من `playhead_ms` ⇒ إيقاف/استئناف/انتقال حتمية.
- **أصول بمعرّف:** `vehicle.tank.medium_01` — لا مسارات ملفات في المشاهد.
- **عقد واحد في 3 أماكن** (كود/مخطط/وثيقة) يفرضه `check_contracts.py`.

---

## الحالة الحقيقية (بلا مبالغة)

| البند | الحالة | الدليل |
|-------|--------|--------|
| نواة المحرك (7 مكونات) | ✅ مكتوبة + مُختبرة آليًا | `tests/`, 87 حالة |
| صيغة السيناريو + مدقق | ✅ | `SCENE_FORMAT.md`, `scene.schema.json` |
| المشهد التجريبي (20 حدثًا) | ✅ بيانات صالحة | `demo_scenarios/vertical_slice_01.json` |
| الاستوديو اللمسي | ✅ مكتوب | `scripts/studio/studio_screen.gd` |
| مدققات ثابتة | ✅ 4 تعمل | `tools/validators/` |
| **تشغيل مجموعة Godot** | ✅ **نُفّذ في CI** | 87/87 حالة ناجحة، 315 تحقّقًا (Run [47596226328](https://github.com/mimr5445-dev/Rakanws/actions/runs/47596226328)) |
| **بناء APK** | ✅ **نُفّذ في CI** | `RakanWS-debug-apk` — 28,449,537 بايت، arm64-v8a، Artifact من نفس التشغيل |
| **التثبيت والتشغيل على جهاز** | ✅ **مُتحقَّق** | أبلغ صاحب المشروع: «تثبت واشتغل» (بناء `7bb15ba`) |
| **اللمس داخل الاستوديو / صحة المشهد على الجهاز** | ❌ لم يُختبر | يحتاج جولة تجربة منظمة من صاحب المشروع |
| **الأداء والذاكرة على جهاز** | ❌ لم تُقس | لا يوجد أي رقم FPS أو ذاكرة حتى الآن |
| **تصدير MP4** | ❌ غير منفّذ | خطة في `docs/VIDEO_EXPORT.md` |
| الأصول | ⚠️ أشكال أولية + أصوات مولّدة | `ASSET_INDEX.md` |

**كيف يُبنى APK الآن:** ببناء Gradle كامل (`use_gradle_build=true`). الأمر
`godot --install-android-build-template` يتوقّف في المحرر بلا واجهة (ERR-019)،
فالقالب يُثبَّت بسكربت `tools/build/install_android_template.py` يعيد إنتاج نفس
الخطوات خارج المحرر. صار `min_sdk`/`target_sdk` و`AndroidManifest.xml` قابلًا
للتعديل، والحجم ≈80 MB في Debug بسبب مكتبات Java/Kotlin الكاملة. أُضيفت نواة
إضافة Godot Android v2، وCI مهيأ لبنائها كـAAR ودمجها في APK؛ هي إثبات لمسار
الإضافة فقط، ولا تنفذ بعد `FileProvider` أو مشاركة الملفات. التفاصيل في
`docs/ANDROID_BUILD.md` §2.1–2.2.

التفاصيل والبنود المفتوحة: [`docs/operations/WORK_LOG.md`](docs/operations/WORK_LOG.md) و[`ERROR_LOG.md`](docs/operations/ERROR_LOG.md).

---

## المساهمة

اقرأ `docs/CONTRIBUTION_RULES.md`. باختصار: فرع لكل مهمة، اختبار لكل تغيير في النواة،
توثيق لكل تغيير مؤثر، ولا دمج بلا CI أخضر.

## الترخيص

الكود: خاص بـ RakanWS (لم يُحدد ترخيص مفتوح بعد).
Godot: MIT · Cairo: OFL-1.1. انظر `docs/indexes/DEPENDENCY_INDEX.md` §5.
