# نظام الصوت والموسيقى

**الغرض:** توقيت الصوت وربطه بأحداث السيناريو، مع إدارة تحميل ومزج مستقرّة على الهاتف.
**المصدر:** `scripts/core/audio/audio_director.gd`، `content/asset_packs/core_fx/audio/`.
**المسؤولية:** أي صوت جديد = أصل `sound`/`music` بمساره؛ لا كود جديد في السيناريو.

---

## 1. العقد

```gdscript
audio.setup(root: Node, registry: AssetRegistry)
audio.play(asset_id, volume_db := 0.0, pitch := 1.0, spatial_position := null) -> bool
audio.preload_assets(asset_ids)     # تدفئة عند تحميل المشهد
audio.stop_all()                    # عند stop/seek
```

`true` = تم تشغيل صوت فعلًا. `false` = الأصل غير مسجل أو ملفه مفقود (بلا انهيار).

---

## 2. النواقل (Buses)

| Bus | الاستخدام | الحالة |
|-----|-----------|--------|
| `SFX` | مؤثرات وأصوات عالمية | **غير منشأة في `default_bus_layout` بعد** ⇒ الكود يسقط إلى `Master` |
| `Music` | موسيقى الخلفية | نفس الحالة |
| `Master` | الافتراضي | متاح دائمًا |

`AudioDirector._resolve_bus` يتحقق من `AudioServer.get_bus_index` ويسقط إلى `Master` عند الغياب.
**بند مفتوح:** إنشاء `default_bus_layout.tres` مع ناقلين وضاغط على Master — مسجل في `WORK_LOG.md`.

---

## 3. البركة (Pool)

- 12 × `AudioStreamPlayer` (غير موضعي) + 4 × `AudioStreamPlayer3D` (موضعي) تُنشأ مرة واحدة.
- الغرض: **منع تخصيص ذاكرة أثناء اللعب** (سبب رئيسي لتعثّر الإطارات على Android).
- التوزيع دوراني (`round-robin`) ⇒ لا تخصيص ولا انتظار GC.
- الموضعي يُستخدم عند تمرير `params.position` في حدث `play_sound` (مثل صوت ارتطام).

---

## 4. الربط بالخط الزمني

| الحدث | السلوك |
|-------|--------|
| `play_sound` | يشغّل الأصل بالـ `volume_db`/`pitch`/`position` |
| `shoot` مع `sound` | يشغّل صوت المدفع عند نقطة الارتباط الموضعية |
| ارتطام مقذوف | `SceneRuntime._do_shoot` يعيد تشغيل صوت الارتطام أخفض + رجّة كاميرا |

`_collect_audio_assets()` يجمع كل أصوات المشهد ويدفّئها مسبقًا عند التحميل.

---

## 5. التزامن والإيقاف

- الصوت **لا** يملك مؤقتًا؛ ينطلق من `Timeline.event_fired`.
- `pause`: الأصوات الجارية تكمل (سلوك Godot الافتراضي) — قرار مقصود للمرحلة الحالية.
  **بند مفتوح** لتحسين: `AudioServer.set_bus_mute` على `SFX` عند الإيقاف، وضبط `stream_paused`.
- `stop`/`seek`: `stop_all()` يقطع كل شيء (إعادة التشغيل تبدأ نظيفة).
- `restore(snapshot)` لا يُعيد صوتًا في منتصفه — يستحيل بصدق، والإيقاف هو السلوك السينمائي الصحيح.

---

## 6. الأصول الحالية — تنبيه صريح

أصوات `cannon_fire.wav`, `metal_hit.wav`, `tank_idle.wav`, `tense_drive.wav`
**مولَّدة برمجيًا** عبر `tools/asset_importers/generate_placeholder_audio.py`
(نويز + نغمات جيبية + أصداف). الغرض إثبات المسار:

```
معرّف الأصل → media → AudioStream → AudioStreamPlayer → حدث في الزمن
```

**ليست** صوتًا نهائيًا، ولا تُعتمد كمرجع جودة. استبدالها لاحقًا لا يغيّر أي معرّف.

---

## 7. التصدير إلى فيديو (المرحلة 5)

الصوت في MP4 يحتاج اختلاطًا حتميًا خارج الزمن الحقيقي:
- تسجيل الصوت بـ `AudioEffectRecord` أو إعادة تشغيل المشهد بإطارات ثابتة مع محرّك صوت offline.
- ثم mux الصوت مع الفيديو (MediaMuxer أو FFmpeg).
- التفاصيل في `docs/VIDEO_EXPORT.md`. **لم يُنفَّذ ولا يُدّعى.**

---

## 8. المطلوب لاحقًا

1. `default_bus_layout.tres` بناقلين + Limiter على Master.
2. `AudioEffectCompressor`/`Limiter` لمنع القطع عند توالي الانفجارات.
3. مزامنة دقيقة مع التصدير (خطوة إطارات ثابتة).
4. قنوات الموسيقى (intro/loop/outro) عبر `AudioStreamPlaylist` أو منطق بسيط في مدير.
5. اختبار وحدة لمزج المستويات (تحقق من `volume_db` المطبّق).
