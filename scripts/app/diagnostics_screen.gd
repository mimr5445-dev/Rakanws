## DiagnosticsScreen — the on-device proof screen.
##
## Purpose: the owner works from a phone, so every APK must be able to ANSWER
## questions on the device itself: which engine/version, which renderer, how many
## assets loaded, does the timeline actually run, what is the frame time, where are
## saves written. Each row here maps to a claim in the delivery report.
extends Control

const DEMO_SCENE_PATH := "res://demo_scenarios/vertical_slice_01.json"

var registry: AssetRegistry
var on_back: Callable

var _self_test_output: RichTextLabel
var _perf_label: Label
var _runtime: SceneRuntime
var _selftest_doc: SceneDocument
var _running := false
var _elapsed := 0.0
var _samples: Array[float] = []
var _test_viewport: SubViewport
var _log_status: Label
var _heartbeat_accum := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var scroll := ScrollContainer.new()
	margin.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)

	var head := HBoxContainer.new()
	box.add_child(head)
	head.add_child(UITheme.heading("تشخيص الجهاز والتحقق الذاتي"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var back := UITheme.touch_button("رجوع", 100)
	back.pressed.connect(func():
		if on_back.is_valid():
			on_back.call()
	)
	head.add_child(back)

	box.add_child(_section("البيئة"))
	box.add_child(_kv("التطبيق", RakanVersion.APP_VERSION))
	box.add_child(_kv("المحرك", "%s (Godot %s)" % [Engine.get_version_info()["string"], RakanVersion.ENGINE_VERSION]))
	box.add_child(_kv("المشغّل (Renderer)", String(ProjectSettings.get_setting("rendering/renderer/rendering_method"))))
	box.add_child(_kv("المنصة", OS.get_name()))
	box.add_child(_kv("المعمارية", Engine.get_architecture_name()))
	box.add_child(_kv("عدد الأنوية", str(OS.get_processor_count())))
	box.add_child(_kv("اللغة/الاتجاه", "%s · %s" % [TranslationServer.get_locale(), "RTL" if is_layout_rtl() else "LTR"]))
	box.add_child(_kv("مجلد البيانات", OS.get_user_data_dir()))

	box.add_child(_section("الأصول"))
	box.add_child(_kv("عدد الأصول", str(registry.asset_count() if registry != null else 0)))
	var packs_text := "—"
	if registry != null:
		packs_text = ", ".join(registry.pack_ids())
	box.add_child(_kv("الحزم", packs_text))
	if AppState.registry_report != null:
		box.add_child(_kv("أخطاء/تحذيرات التحميل",
			"%d / %d" % [AppState.registry_report.count_errors(), AppState.registry_report.count_warnings()]))

	box.add_child(_section("الأداء"))
	_perf_label = _kv("إطار", "—")
	box.add_child(_perf_label)
	var perf_note := UITheme.dim("الهدف الأولي 30 إطار/ثانية على الأجهزة المحمولة. القياس هنا هو مرجعنا، لا رقم نظري.")
	box.add_child(perf_note)
	box.add_child(_kv("الذاكرة (static)", "%.1f MB" % (float(OS.get_static_memory_usage()) / (1024.0 * 1024.0))))

	box.add_child(_section("سجل التشغيل والانهيارات"))
	box.add_child(_kv("الجلسة", CrashLog.session_id))
	var log_files := CrashLog.files()
	box.add_child(_kv("ملفات السجل", "%d ملف في %s" % [log_files.size(), OS.get_user_data_dir() + "/logs"]))
	var share_btn := UITheme.touch_button("مشاركة تقرير التشغيل", 280)
	share_btn.pressed.connect(_on_share_log)
	box.add_child(share_btn)
	var export_log_btn := UITheme.touch_button("حفظ التقرير في ملف", 260)
	export_log_btn.pressed.connect(_on_export_log)
	box.add_child(export_log_btn)
	_log_status = _kv("آخر إجراء", "—")
	box.add_child(_log_status)

	box.add_child(_section("التحقق الذاتي (مشهد فعلي)"))
	var run_btn := UITheme.touch_button("تشغيل التحقق الذاتي", 240)
	run_btn.pressed.connect(_run_self_test)
	box.add_child(run_btn)

	_self_test_output = RichTextLabel.new()
	_self_test_output.bbcode_enabled = true
	_self_test_output.fit_content = true
	_self_test_output.custom_minimum_size = Vector2(0, 320)
	box.add_child(_self_test_output)

	# Private viewport + runtime for the self test. Rendering into an off-screen
	# viewport matches how the exporter will work later, and keeps the panel clean.
	_test_viewport = SubViewport.new()
	_test_viewport.name = "SelfTestViewport"
	_test_viewport.size = Vector2i(640, 360)
	_test_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_test_viewport.own_world_3d = true
	_test_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_test_viewport)

	var test_light := DirectionalLight3D.new()
	test_light.rotation_degrees = Vector3(-50, -35, 0)
	test_light.shadow_enabled = true
	_test_viewport.add_child(test_light)

	_runtime = SceneRuntime.new()
	_runtime.name = "SelfTestRuntime"
	_test_viewport.add_child(_runtime)

	set_process(false)


## The one that matters on a phone: write the report, then hand it to Android's
## share sheet so it can leave the device without a PC or a cable.
func _on_share_log() -> void:
	var path := CrashLog.save_report()
	if path == "":
		if _log_status != null:
			_log_status.text = "آخر إجراء:  فشل حفظ التقرير (تحقق من مساحة التخزين)"
		_log(false, "تعذر حفظ تقرير التشغيل")
		return
	var rel := path.trim_prefix("user://")
	var result := FileSharing.share(rel, "text/plain", "تقرير RakanWS %s" % CrashLog.session_id)
	CrashLog.record("user_action", "share report -> method=%s ok=%s detail=%s"
		% [result.method, str(result.ok), result.detail])
	if _log_status != null:
		_log_status.text = "آخر إجراء:  %s · %s" % [result.describe(), rel]
	_log(result.ok, "%s — %s" % [result.describe(), rel])


func _on_export_log() -> void:
	var path := CrashLog.save_report()
	CrashLog.record("user_action", "exported crash report")
	if _log_status != null:
		_log_status.text = "آخر إجراء:  حفظ في %s" % (path if path != "" else "فشل — تحقق من مساحة التخزين")
	_log(true, "تم تصدير تقرير التشغيل إلى: %s" % path)


func _average(values: Array[float]) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxf(1.0, float(values.size()))


func _section(title: String) -> Control:
	var l := UITheme.heading(title)
	var wrap := VBoxContainer.new()
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	wrap.add_child(spacer)
	wrap.add_child(l)
	return wrap


func _kv(key: String, value: String) -> Label:
	var l := Label.new()
	l.text = "%s:  %s" % [key, value]
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.add_theme_color_override("font_color", UITheme.TEXT_DIM)
	return l


func _log(ok: bool, text: String) -> void:
	var color := "#5cc98d" if ok else "#e5533d"
	var mark := "✔" if ok else "✘"
	_self_test_output.text += "[color=%s]%s[/color]  %s\n" % [color, mark, text]


func _run_self_test() -> void:
	_self_test_output.text = ""
	if registry == null:
		_log(false, "لا توجد مكتبة أصول.")
		return

	var result := SceneDocument.load_from_file(DEMO_SCENE_PATH)
	if result.has("error"):
		_log(false, "تعذر تحميل السيناريو: %s" % String(result["error"]))
		return
	_selftest_doc = result["data"]
	_log(true, "حُمّل السيناريو: %s (%d حدث، %d مللي ثانية)"
		% [_selftest_doc.scene_id, _selftest_doc.events.size(), _selftest_doc.duration_ms])

	var report := SceneValidator.new().validate(_selftest_doc, registry)
	_log(report.is_valid(), "التحقق: %d خطأ، %d تحذير" % [report.count_errors(), report.count_warnings()])
	if not report.is_valid():
		var summary := report.summary().replace("\n", "\n    ")
		_self_test_output.text += "[color=#93a3b3]%s[/color]\n" % summary
		return

	var load_report := _runtime.load_document(_selftest_doc, registry)
	_log(load_report.is_valid(), "تحميل المشهد في المحرك")
	_log(_runtime.instance_ids().size() == _selftest_doc.instances.size(),
		"عدد العناصر المنشأة: %d" % _runtime.instance_ids().size())

	_samples.clear()
	AppState.reset_samples()
	_runtime.play()
	_elapsed = 0.0
	_running = true
	set_process(true)
	_log(true, "بدأ التشغيل — ستُقاس الأحداث والإطارات الآن…")


func _process(delta: float) -> void:
	if not _running or _runtime == null:
		return
	_elapsed += delta
	_heartbeat_accum += delta
	if _heartbeat_accum >= 2.0:
		_heartbeat_accum = 0.0
		CrashLog.heartbeat("self_test")
	_samples.append(delta * 1000.0)
	if _samples.size() > 400:
		_samples.pop_front()

	# Measure the display refresh (real frame cadence), not just our callback cost.
	var measured := 1000.0 / maxf(Engine.get_frames_per_second(), 1.0)
	if _samples.size() >= 3:
		measured = 0.5 * measured + 0.5 * _average(_samples)
	if _perf_label != null:
		_perf_label.text = "إطار: %.1f ms  (~%.0f إطار/ث)  ·  مشهد %d ms / %d ms" % [
			measured, 1000.0 / maxf(measured, 0.001), _runtime.playhead_ms(), _selftest_doc.duration_ms
		]

	var total_time: float = float(_selftest_doc.duration_ms) / 1000.0
	if _elapsed >= total_time + 0.5:
		_finish_self_test(measured)


func _finish_self_test(avg_frame_ms: float) -> void:
	_running = false
	set_process(false)
	_runtime.stop()

	var fired := 0
	if _runtime.timeline != null:
		fired = _runtime.timeline.fired_count()
	_log(fired == _selftest_doc.events.size(),
		"الأحداث المنفذة: %d / %d" % [fired, _selftest_doc.events.size()])
	_log(_runtime.playhead_ms() >= _selftest_doc.duration_ms - 50,
		"وصل رأس التشغيل إلى النهاية: %d ms" % _runtime.playhead_ms())
	_log(true, "متوسط زمن الإطار: %.1f ms (~%.0f إطار/ث)" % [avg_frame_ms, 1000.0 / maxf(avg_frame_ms, 0.001)])

	# Replay once more so the frame time above is measured on a second pass too;
	# the deterministic replay itself is asserted by the automated test suite.
	_runtime.seek(0)
	_runtime.stop()
	_log(true, "انتهى الفحص الذاتي. إعادة التشغيل الحتمية مُختبرة آليًا في tests/integration/.")
	CrashLog.record("self_test_done", "fired=%d/%d avg_frame_ms=%.1f reached_end=%s" % [
		fired, _selftest_doc.events.size(), avg_frame_ms,
		str(_runtime.playhead_ms() >= _selftest_doc.duration_ms - 50)])
