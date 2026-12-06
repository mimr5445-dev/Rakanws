# نظام الخط الزمني

**الغرض:** تعريف كيف يُقاس الزمن في RakanWS، ولماذا لا يوجد مؤقت ثانٍ.
**المصدر:** `scripts/core/timeline/timeline.gd` + `tests/unit/test_timeline.gd` (26 اختبارًا).
**المسؤولية:** أي ميزة تحتاج وقتًا تقرأه من هنا.

---

## 1. التعاقد الأساسي

```gdscript
var tl := Timeline.new()
tl.configure(duration_ms, events)     # مرة واحدة
tl.play() / tl.pause() / tl.resume() / tl.stop() / tl.seek(ms) / tl.set_speed(f)
tl.process(delta_ms)                  # كل إطار، الزمن يُمرَّر من المالك
tl.event_fired  → SceneEvent
tl.playhead_changed → int
tl.state_changed → State {STOPPED, PLAYING, PAUSED}
tl.finished / tl.looped
```

**لا تستدعي `Timeline` `Time.get_ticks_msec()` داخليًا.** الزمن يدخل عبر `process`.
السبب: اختبار دقيق بلا انتظار حقيقي، وتحديد سلوك `seek` و`pause` بدقة.
الاختبارات تشغّل 40 إطارًا افتراضيًا كأنها ثانية — بلا `sleep`.

---

## 2. قواعد الإطلاق

| الحالة | السلوك |
|--------|--------|
| حدث عند `T` | يُطلق **مرة واحدة** عند بلوغ `playhead ≥ T` |
| نفس `time_ms` | تُطلق كلها في نفس الإطار (**توازي مقصود**) |
| `depends_on` غير مُطلق | يُؤجَّل الحدث حتى يُطلق التابع، ولو حان وقته |
| سلسلة تبعيات | تُحل داخل الإطار نفسه (a→b→c في تمريرة واحدة) |
| `seek` أمامي | تُطلق الأحداث التي تجاوزتها |
| `seek` خلفي | يُعاد بناء مجموعة "المُطلق" ⇒ إعادة التشغيل صحيحة |
| `pause` | `playhead` يتجمد؛ لا حدث يُطلق |
| `resume` | يستمر من نفس النقطة، لا من الصفر |
| `stop`/`reset` | `playhead=0`، تُفك التبعيات، تُمسح الحالة ⇒ قابل للإعادة |
| `looping` | يعود إلى 0 عند النهاية ويُطلق `looped` |

---

## 3. الحتمية (الأهم)

نفس السيناريو + نفس التسلسل الزمني = **نفس النتيجة**، بغض النظر عن معدل الإطارات.

- الحركة مُعرّفة كدالة في `playhead_ms` وليس كـ `Tween` حر.
- المقذوفات تُدمج بزمن المشهد لا بزمن الإطار.
- الاختبار `test_replay_is_deterministic` يثبت أن إعادة التشغيل تعطي نفس عدد الأحداث ونفس الموقع النهائي.

**الاستثناء الموثق:** `play_animation` يستخدم `Tween` (تحريك جمالي زخرفي، لا يؤثر على المنطق)،
و`EffectsDirector` تنشئ جسيمات عشوائية للعرض. لا يُعتمد عليهما في منطق السيناريو.

---

## 4. لماذا لا يستخدم كل مدير مؤقته

لو استخدم الصوت مؤقّره والكاميرا مؤقّتها:
- `pause` يحتاج إيقاف كل شيء يدويًا (ونسيان واحد = تشتت).
- `seek` غير قابل للتنفيذ بصدق.
- اختبار التزامن مستحيل.

لهذا: **مدير واحد للزمن**، والباقي إما يُستدعى بحدث أو يُدار بـ `playhead`.

---

## 5. خصائص المستخدم

| الخاصية | التنفيذ | الاختبار |
|---------|---------|----------|
| Start | `play()` | `test_playback_speed_affects_playhead` |
| Pause | `pause()` | `test_pause_freezes_playhead_and_events` |
| Resume | `resume()` | `test_resume_continues_from_paused_position` |
| Stop | `stop()` | `test_stop_resets_and_allows_replay` |
| Reset | `reset()` | `test_reset_during_playback_replays` |
| Seek | `seek(ms)` | `test_seek_forward_fires_passed_events`, `test_seek_backward_rearms_events` |
| Playback speed | `set_speed(0.05..8.0)` | `test_speed_is_clamped` |
| Duration | `configure(duration, …)` | `test_finished_signal_and_state` |
| Looping | `looping = true` | `test_looping_restarts_playhead` |
| Sequential | ترتيب زمني طبيعي | `test_events_fire_in_time_order` |
| Parallel | نفس `time_ms` | `test_parallel_events_fire_together` |
| Dependencies | `depends_on` | 4 اختبارات تبعية |

---

## 6. القيد المعروف

عند `seek` إلى منتصف حركة، **لا** تُعاد بناء الحركة الجارية؛ يعيد `SceneRuntime` العناصر إلى
مواقعها في المستند. هذا سلوك صادق (لا ندّعي دقة غير موجودة) ومسجّل في `ERROR_LOG.md` كـ `KNOWN-LIMITATION`
مع خطة: تسجيل حالات وسيطة (keyframes) عند الحاجة للتصدير الدقيق.

---

## 7. ما يُبنى فوقه لاحقًا

- تصدير الفيديو: يشغّل الـ Timeline بخطوة ثابتة (`1/fps`) ⇒ إطارات حتمية.
- تحرير السحب في الخط الزمني: يعدّل `time_ms` ثم يعيد `configure`.
- تسجيل وإعادة: `Timeline` قابلة للتسلسل عبر `events()` + الحالة.
