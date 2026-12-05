## StudioScreen — the tactile production surface (Phase 3 of the roadmap).
##
## Layout (portrait-first, 3 stacked zones):
##   [ top bar ]            file name / validation chip / diagnostics / save
##   [ viewport ]           3D scene + touch selection + drag-to-move gizmo
##   [ dock ]               collapsible: Library | Inspector | Timeline
##   [ transport ]          play / pause / stop / scrub + time readout
##
## This file is deliberately a *view*: all scene logic lives in SceneRuntime and
## all persistence in ProjectStore. Adding a feature here must not add asset-specific
## branches (Constitution Art. 1).
extends Control

const DEMO_SCENE := "res://demo_scenarios/vertical_slice_01.json"
const PICK_RADIUS_PX := 70.0

@export var initial_scene_path: String = DEMO_SCENE

var registry: AssetRegistry
var runtime: SceneRuntime
var store: ProjectStore
var document: SceneDocument

var _viewport_root: SubViewportContainer
var _viewport: SubViewport
var _world_host: Node3D

var _title_label: Label
var _validation_chip: Label
var _issues_label: RichTextLabel
var _dock_tabs: HBoxContainer
var _dock_body: MarginContainer
var _library_list: VBoxContainer
var _inspector_box: VBoxContainer
var _timeline_box: VBoxContainer
var _transport_time: Label
var _play_button: Button
var _drag_hint: Label
var _toast: Label

var _tracks: Dictionary = {}   # track name -> VBox-like row container
var _event_chips: Array[Dictionary] = []  # { event, button }
var _scrubber: HSlider
var _selected_instance: String = ""
var _dragging: bool = false
var _drag_offset: Vector3 = Vector3.ZERO
var _dock_mode: String = "library"
var _scrubbing: bool = false


func _ready() -> void:
	store = ProjectStore.new()
	_build_ui()
	_connect_runtime()
	load_scene_from_path(initial_scene_path)


# --------------------------------------------------------------------- UI

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	root.add_child(_build_top_bar())

	_viewport_root = SubViewportContainer.new()
	_viewport_root.name = "ViewportHost"
	_viewport_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewport_root.stretch = true
	_viewport_root.gui_input.connect(_on_viewport_input)
	root.add_child(_viewport_root)

	_viewport = SubViewport.new()
	_viewport.name = "SceneViewport"
	_viewport.handle_input_locally = false
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.own_world_3d = true
	_viewport_root.add_child(_viewport)

	_world_host = Node3D.new()
	_world_host.name = "WorldHost"
	_viewport.add_child(_world_host)

	_world_host.add_child(_build_studio_light())

	_drag_hint = Label.new()
	_drag_hint.text = ""
	_drag_hint.add_theme_color_override("font_color", UITheme.ACCENT)
	_drag_hint.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_drag_hint.position = Vector2(-320, 8)
	_viewport_root.add_child(_drag_hint)

	root.add_child(_build_dock())
	root.add_child(_build_transport())

	_toast = Label.new()
	_toast.add_theme_color_override("font_color", UITheme.OK)
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_toast.position = Vector2(16, -150)
	_toast.visible = false
	add_child(_toast)


func _build_top_bar() -> Control:
	var bar := PanelContainer.new()
	var row := HBoxContainer.new()
	bar.add_child(row)

	_title_label = Label.new()
	_title_label.text = "RakanWS"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bold := UITheme.font_bold()
	if bold != null:
		_title_label.add_theme_font_override("font", bold)
	row.add_child(_title_label)

	_validation_chip = Label.new()
	_validation_chip.text = "—"
	row.add_child(_validation_chip)

	var files_btn := UITheme.touch_button("المشاهد", 110)
	files_btn.pressed.connect(_open_scene_browser)
	row.add_child(files_btn)

	var diag_btn := UITheme.touch_button("⚙", 56)
	diag_btn.pressed.connect(func(): get_parent().get_parent().call("show_diagnostics"))
	row.add_child(diag_btn)

	var save_btn := UITheme.touch_button("حفظ", 84)
	save_btn.pressed.connect(_on_save)
	row.add_child(save_btn)

	return bar


func _build_studio_light() -> Node3D:
	var root := Node3D.new()
	root.name = "StudioLighting"
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -40, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_energy = 0.35
	fill.light_color = Color(0.7, 0.8, 1.0)
	root.add_child(fill)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.06, 0.07, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.11)
	env.fog_density = 0.004
	we.environment = env
	root.add_child(we)
	return root


func _build_dock() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 268)

	var box := VBoxContainer.new()
	panel.add_child(box)

	_dock_tabs = HBoxContainer.new()
	box.add_child(_dock_tabs)
	var tabs := [["library", "المكتبة"], ["inspector", "الخصائص"], ["timeline", "الخط الزمني"]]
	for t in tabs:
		var b := UITheme.touch_button(String(t[1]), 120)
		b.toggle_mode = true
		b.button_pressed = (String(t[0]) == "library")
		b.pressed.connect(func(): _set_dock_mode(String(t[0])))
		_dock_tabs.add_child(b)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_dock_body = MarginContainer.new()
	_dock_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_dock_body)

	_library_list = VBoxContainer.new()
	_inspector_box = VBoxContainer.new()
	_timeline_box = VBoxContainer.new()
	_dock_body.add_child(_library_list)
	_dock_body.add_child(_inspector_box)
	_dock_body.add_child(_timeline_box)
	_inspector_box.visible = false
	_timeline_box.visible = false

	return panel


func _build_transport() -> Control:
	var bar := PanelContainer.new()
	var col := VBoxContainer.new()
	bar.add_child(col)

	_scrubber = HSlider.new()
	_scrubber.min_value = 0
	_scrubber.max_value = 1000
	_scrubber.step = 1
	_scrubber.custom_minimum_size = Vector2(0, 40)
	_scrubber.drag_started.connect(func(): _scrubbing = true)
	_scrubber.drag_ended.connect(_on_scrub_released)
	_scrubber.value_changed.connect(_on_scrub_changed)
	col.add_child(_scrubber)

	var row := HBoxContainer.new()
	col.add_child(row)

	var rewind := UITheme.touch_button("⏮", 64)
	rewind.pressed.connect(func(): _transport("stop"))
	row.add_child(rewind)

	_play_button = UITheme.touch_button("▶", 96)
	_play_button.pressed.connect(_transport.bind("toggle"))
	row.add_child(_play_button)

	var stop := UITheme.touch_button("■", 64)
	stop.pressed.connect(func(): _transport("stop"))
	row.add_child(stop)

	_transport_time = Label.new()
	_transport_time.text = "--:--.-- / --:--.--"
	_transport_time.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transport_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_transport_time)

	var speed := OptionButton.new()
	speed.add_item("0.5×", 0)
	speed.add_item("1×", 1)
	speed.add_item("2×", 2)
	speed.selected = 1
	speed.custom_minimum_size = Vector2(92, UITheme.TOUCH_MIN)
	speed.item_selected.connect(func(idx):
		var speeds := [0.5, 1.0, 2.0]
		if runtime != null and runtime.timeline != null:
			runtime.timeline.set_speed(speeds[idx])
	)
	row.add_child(speed)

	return bar


# ---------------------------------------------------------------- runtime

func _connect_runtime() -> void:
	runtime = SceneRuntime.new()
	runtime.name = "SceneRuntime"
	runtime.set_process_unhandled_input(false)
	_world_host.add_child(runtime)

	runtime.scene_loaded.connect(_on_scene_loaded)
	runtime.playhead_changed.connect(_on_playhead_changed)
	runtime.state_changed.connect(_on_state_changed)
	runtime.event_handled.connect(_on_event_handled)


func load_scene_from_path(path: String) -> void:
	runtime.registry = registry
	var result := SceneDocument.load_from_file(path)
	if result.has("error"):
		_show_toast("فشل التحميل: %s" % String(result["error"]), true)
		_build_empty_scene()
		return
	load_document(result["data"])


func load_document(doc: SceneDocument) -> void:
	document = doc
	AppState.last_scene_path = doc.scene_id
	_title_label.text = "%s — %s" % [doc.title, doc.scene_id]
	var report := runtime.load_document(doc, registry)
	# `runtime.load_document` already emits `scene_loaded`, handled above.
	if report.is_valid():
		runtime.seek(0)
		_build_timeline_view()
		_build_library()
		_select_instance("")


func _build_empty_scene() -> void:
	var doc := SceneDocument.create_empty("untitled_scene")
	load_document(doc)


func _on_scene_loaded(ok: bool, report: ValidationReport) -> void:
	# The dock may not exist yet on the very first call from _ready().
	if _validation_chip == null:
		return
	if ok:
		_validation_chip.text = "✔ صالح"
		_validation_chip.add_theme_color_override("font_color", UITheme.OK)
		_issues_label_refresh(report)
	else:
		_validation_chip.text = "✖ %d خطأ" % report.count_errors()
		_validation_chip.add_theme_color_override("font_color", UITheme.DANGER)
		_issues_label_refresh(report)
		_set_dock_mode("inspector")
		_show_toast("تم رفض المشهد: راجع قائمة المشكلات.", true)


func _issues_label_refresh(report: ValidationReport) -> void:
	if _issues_label == null:
		return
	if report.issues.is_empty():
		_issues_label.text = "[color=#5cc98d]لا توجد مشكلات.[/color]"
		return
	var lines: Array[String] = []
	for issue in report.issues:
		var color := "#e5533d" if issue["severity"] == "error" else "#f4b942"
		lines.append("[color=%s]• %s[/color]  [color=#93a3b3]%s (%s)[/color]"
			% [color, issue["code"], issue["message"], issue["path"]])
	_issues_label.text = "\n".join(lines)


func _on_playhead_changed(ms: int) -> void:
	_update_time_label(ms)
	if _scrubber != null and not _scrubbing and document != null and document.duration_ms > 0:
		_scrubber.value = float(ms) / float(document.duration_ms) * 1000.0
	if runtime != null:
		AppState.sample_frame(get_process_delta_time() * 1000.0)


func _on_state_changed(state_name: String) -> void:
	if _play_button == null:
		return
	_play_button.text = "⏸" if state_name == "PLAYING" else "▶"


func _on_event_handled(event_id: String) -> void:
	for chip in _event_chips:
		var ev: SceneEvent = chip["event"]
		if ev.id == event_id:
			var b: Button = chip["button"]
			if b != null and is_instance_valid(b):
				b.modulate = UITheme.ACCENT
				var tw := create_tween()
				tw.tween_property(b, "modulate", Color.WHITE, 0.6)


func _transport(action: String) -> void:
	if runtime == null or document == null:
		return
	match action:
		"toggle":
			if runtime.is_playing():
				runtime.pause()
			elif runtime.timeline != null and runtime.timeline.state == Timeline.State.PAUSED:
				runtime.resume()
			else:
				runtime.play()
		"stop":
			runtime.stop()
			_update_time_label(0)
			if _scrubber != null:
				_scrubber.value = 0


func _on_scrub_changed(value: float) -> void:
	if not _scrubbing or document == null or runtime == null:
		return
	var ms := int(value / 1000.0 * float(document.duration_ms))
	_update_time_label(ms)


func _on_scrub_released(_changed: bool) -> void:
	_scrubbing = false
	if document == null or runtime == null:
		return
	runtime.seek(int(_scrubber.value / 1000.0 * float(document.duration_ms)))


func _update_time_label(ms: int) -> void:
	if _transport_time == null or document == null:
		return
	_transport_time.text = "%s / %s" % [_fmt(ms), _fmt(document.duration_ms)]


func _fmt(ms: int) -> String:
	var total_s := int(ms / 1000.0)
	return "%02d:%02d.%02d" % [total_s / 60, total_s % 60, int((ms % 1000) / 10)]


# ------------------------------------------------------------------- dock

func _set_dock_mode(mode: String) -> void:
	_dock_mode = mode
	_library_list.visible = mode == "library"
	_inspector_box.visible = mode == "inspector"
	_timeline_box.visible = mode == "timeline"
	var idx := ["library", "inspector", "timeline"].find(mode)
	for i in _dock_tabs.get_child_count():
		(_dock_tabs.get_child(i) as Button).button_pressed = (i == idx)
	if mode == "inspector":
		_build_inspector()
	elif mode == "timeline":
		_build_timeline_view()


func _build_library() -> void:
	for c in _library_list.get_children():
		c.queue_free()
	if registry == null:
		return

	var groups := [
		["vehicle", "الآليات"], ["character", "الشخصيات"], ["prop", "العناصر"],
		["environment", "البيئات"], ["effect", "المؤثرات"], ["sound", "الأصوات"],
		["music", "الموسيقى"], ["camera_shot", "حركات الكاميرا"], ["transition", "الانتقالات"],
	]
	var section_box := VBoxContainer.new()
	_library_list.add_child(section_box)

	for g in groups:
		var ids := registry.ids_of_type(String(g[0]))
		if ids.is_empty():
			continue
		var header := UITheme.dim("— %s —" % String(g[1]))
		section_box.add_child(header)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		section_box.add_child(flow)
		for id in ids:
			var asset := registry.get_asset(id)
			if asset == null:
				continue
			var b := UITheme.touch_button(asset.display_name, 150)
			b.tooltip_text = "%s\n%s" % [asset.id, asset.description]
			b.pressed.connect(_on_library_asset_pressed.bind(asset))
			flow.add_child(b)

	var issues := VBoxContainer.new()
	_library_list.add_child(issues)
	issues.add_child(UITheme.dim("فحص المشهد:"))
	_issues_label = RichTextLabel.new()
	_issues_label.bbcode_enabled = true
	_issues_label.fit_content = true
	_issues_label.custom_minimum_size = Vector2(0, 60)
	issues.add_child(_issues_label)
	if runtime.last_report != null:
		_issues_label_refresh(runtime.last_report)


func _on_library_asset_pressed(asset: AssetDefinition) -> void:
	if document == null:
		return
	if ["sound", "music", "effect", "camera_shot", "transition"].has(asset.type):
		_show_toast("'%s' يُستخدم عبر حدث في الخط الزمني." % asset.display_name)
		return
	if document.instances.size() >= 40:
		_show_toast("حد العناصر في هذا النموذج 40.", true)
		return

	var base_id := asset.id.get_slice(".", asset.id.get_slice_count(".") - 1)
	var new_id := "%s_%d" % [base_id, document.instances.size() + 1]
	var inst := SceneInstance.new()
	inst.id = new_id
	inst.asset_id = asset.id
	inst.name = asset.display_name
	inst.position = Vector3(randf_range(-4, 4), _rest_height(asset), randf_range(-2, 6))
	var node := runtime.spawn_dynamic(new_id, asset.id, inst.position, Vector3.ZERO, Vector3.ONE)
	if node != null:
		document.add_instance(inst)
		_select_instance(new_id)
		_show_toast("أُضيف: %s" % asset.display_name)


func _rest_height(asset: AssetDefinition) -> float:
	var rep := asset.representation
	match String(rep.get("kind", "box")):
		"box":
			var size = rep.get("size", [1, 1, 1])
			return float(size[1]) * 0.5 if size is Array else 0.5
		"capsule":
			return float(rep.get("height", 1.8)) * 0.5
		"cylinder":
			return float(rep.get("height", 1.0)) * 0.5
		"sphere":
			return float(rep.get("radius", 0.5))
		_:
			return 0.0


# -------------------------------------------------------------- inspector

func _build_inspector() -> void:
	for c in _inspector_box.get_children():
		c.queue_free()

	if _issues_label != null and runtime.last_report != null and not runtime.last_report.is_valid():
		_inspector_box.add_child(UITheme.heading("مشكلات التحقق"))
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.custom_minimum_size = Vector2(0, 90)
		_issues_label_refresh(runtime.last_report)
		rtl.text = _issues_label.text
		_inspector_box.add_child(rtl)

	_inspector_box.add_child(UITheme.heading("خصائص العنصر"))

	if _selected_instance == "":
		_inspector_box.add_child(UITheme.dim("لم يتم تحديد عنصر. المس عنصرًا في مساحة العرض."))
	else:
		var inst := document.get_instance(_selected_instance) if document != null else null
		if inst == null:
			_inspector_box.add_child(UITheme.dim("العنصر غير موجود."))
			return
		var asset := registry.get_asset(inst.asset_id)

		var name_lbl := Label.new()
		name_lbl.text = "%s  (%s)" % [inst.name, inst.id]
		_inspector_box.add_child(name_lbl)
		if asset != null:
			_inspector_box.add_child(UITheme.dim("%s · %s · %s" % [asset.id, asset.type, asset.display_name]))

		_inspector_box.add_child(_vec_editor("الموقع (متر)", inst.position, func(v: Vector3):
			runtime.set_instance_position(_selected_instance, v)
			inst.position = v
		))
		_inspector_box.add_child(_vec_editor("الدوران (درجة)", inst.rotation_deg, func(v: Vector3):
			var node := runtime.instance_node(_selected_instance)
			if node != null:
				node.rotation_degrees = v
			inst.rotation_deg = v
		))

		var row := HBoxContainer.new()
		var del := UITheme.touch_button("حذف العنصر", 140)
		del.add_theme_color_override("font_color", UITheme.DANGER)
		del.pressed.connect(_on_delete_selected)
		row.add_child(del)
		var focus := UITheme.touch_button("تكبير عليه", 140)
		focus.pressed.connect(func():
			var node := runtime.instance_node(_selected_instance)
			if node != null:
				runtime.camera_director.set_base("follow", node, 50.0)
		)
		row.add_child(focus)
		_inspector_box.add_child(row)

		if asset != null and not asset.animations.is_empty():
			_inspector_box.add_child(UITheme.dim("الحركات المتاحة: %s" % ", ".join(asset.animations.keys())))


func _vec_editor(label: String, value: Vector3, on_change: Callable) -> Control:
	var box := VBoxContainer.new()
	box.add_child(UITheme.dim(label))
	var row := HBoxContainer.new()
	box.add_child(row)
	var axes := ["X", "Y", "Z"]
	var vals := [value.x, value.y, value.z]
	var spins: Array[SpinBox] = []
	for i in 3:
		var lbl := Label.new()
		lbl.text = axes[i]
		lbl.add_theme_color_override("font_color", UITheme.TEXT_DIM)
		row.add_child(lbl)
		var sb := SpinBox.new()
		sb.min_value = -200
		sb.max_value = 200
		sb.step = 0.1
		sb.value = vals[i]
		sb.custom_minimum_size = Vector2(96, UITheme.TOUCH_MIN)
		sb.value_changed.connect(func(_v):
			var v := Vector3(spins[0].value, spins[1].value, spins[2].value)
			on_change.call(v)
		)
		spins.append(sb)
		row.add_child(sb)
	return box


func _on_delete_selected() -> void:
	if document == null or _selected_instance == "":
		return
	var node := runtime.instance_node(_selected_instance)
	if node != null:
		node.queue_free()
	var kept: Array[SceneInstance] = []
	for inst in document.instances:
		if inst.id != _selected_instance:
			kept.append(inst)
	document.instances = kept
	_selected_instance = ""
	_build_inspector()


# --------------------------------------------------------------- timeline

func _build_timeline_view() -> void:
	for c in _timeline_box.get_children():
		c.queue_free()
	_event_chips.clear()
	if document == null:
		return

	_timeline_box.add_child(UITheme.dim("اسحب على الشريط للانتقال. المس حدثًا للانتقال إليه."))

	var tracks_order := ["camera", "motion", "action", "audio", "effects", "ui"]
	var by_track: Dictionary = {}
	for ev in document.events_in_order():
		var t := ev.track if ev.track != "" else "action"
		if not by_track.has(t):
			by_track[t] = []
		by_track[t].append(ev)
	for t in by_track.keys():
		if not tracks_order.has(t):
			tracks_order.append(t)

	for track in tracks_order:
		if not by_track.has(track):
			continue
		_timeline_box.add_child(UITheme.dim("— %s —" % _track_label(track)))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		_timeline_box.add_child(flow)
		for ev in by_track[track]:
			var b := UITheme.touch_button(_event_chip_text(ev), 132)
			b.add_theme_font_size_override("font_size", UITheme.FONT_SIZE_SMALL)
			b.tooltip_text = "%s @ %d ms\n%s" % [ev.type, ev.time_ms, JSON.stringify(ev.params)]
			b.pressed.connect(func(): _on_event_chip_pressed(ev))
			flow.add_child(b)
			_event_chips.append({"event": ev, "button": b})


func _event_chip_text(ev: SceneEvent) -> String:
	return "%s\n%s" % [_fmt(ev.time_ms), ev.type]


func _track_label(track: String) -> String:
	match track:
		"camera": return "كاميرا"
		"motion": return "حركة"
		"action": return "أحداث"
		"audio": return "صوت"
		"effects": return "مؤثرات"
		"ui": return "واجهة"
		_: return track


func _on_event_chip_pressed(ev: SceneEvent) -> void:
	if runtime == null:
		return
	runtime.seek(ev.time_ms)
	_show_toast("%s @ %s" % [ev.type, _fmt(ev.time_ms)])


# ------------------------------------------------------- viewport touching

func _on_viewport_input(event: InputEvent) -> void:
	if runtime == null or document == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_pick_or_drag(_viewport.get_mouse_position())
			else:
				_end_drag()
	elif event is InputEventMouseMotion and _dragging:
		_drag_to(_viewport.get_mouse_position())
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_begin_pick_or_drag(st.position)
		else:
			_end_drag()
	elif event is InputEventScreenDrag and _dragging:
		_drag_to((event as InputEventScreenDrag).position)


func _begin_pick_or_drag(local_pos: Vector2) -> void:
	var hit := _pick_instance(local_pos)
	if hit == "":
		return
	if hit == _selected_instance:
		var node := runtime.instance_node(hit)
		if node != null:
			_dragging = true
			var plane_point := _ground_point(local_pos)
			_drag_offset = node.position - plane_point
			_drag_hint.text = "اسحب على الأرض لتحريك %s" % hit
			_viewport.set_input_as_handled()
		return
	_select_instance(hit)


func _end_drag() -> void:
	if _dragging:
		_dragging = false
		_drag_hint.text = ""
		_build_inspector()


func _drag_to(local_pos: Vector2) -> void:
	if not _dragging or _selected_instance == "":
		return
	var p := _ground_point(local_pos) + _drag_offset
	p.y = runtime.instance_node(_selected_instance).position.y
	runtime.set_instance_position(_selected_instance, p)
	var inst := document.get_instance(_selected_instance)
	if inst != null:
		inst.position = p
	_viewport.set_input_as_handled()


## Raycasts the ground plane (y = 0) at a viewport coordinate.
func _ground_point(local_pos: Vector2) -> Vector3:
	var cam := runtime.camera
	if cam == null:
		return Vector3.ZERO
	var from := cam.project_ray_origin(local_pos)
	var dir := cam.project_ray_normal(local_pos)
	if absf(dir.y) < 0.0001:
		return Vector3.ZERO
	var t := -from.y / dir.y
	if t < 0.0:
		t = 100.0
	return from + dir * t


## Screen-space hit test: nearest instance within PICK_RADIUS_PX of the touch.
func _pick_instance(local_pos: Vector2) -> String:
	var cam := runtime.camera
	if cam == null:
		return ""
	var best := ""
	var best_dist := PICK_RADIUS_PX
	for id in runtime.instance_ids():
		var node := runtime.instance_node(id)
		if node == null or not cam.is_position_in_frustum(node.global_position):
			continue
		var screen := cam.unproject_position(node.global_position)
		var d := screen.distance_to(local_pos)
		if d < best_dist:
			best_dist = d
			best = id
	return best


func _select_instance(id: String) -> void:
	_selected_instance = id
	if id == "":
		_drag_hint.text = ""
		if _dock_mode == "inspector":
			_build_inspector()
		return
	_drag_hint.text = "محدد: %s" % id
	if _dock_mode == "inspector":
		_build_inspector()


# -------------------------------------------------------------------- save

func _on_save() -> void:
	if document == null:
		return
	var result := store.save(document)
	if result["ok"]:
		_show_toast("تم الحفظ: %s" % String(result["path"]).get_file())
	else:
		_show_toast(String(result["error"]), true)


func _open_scene_browser() -> void:
	var dialog := AcceptDialog.new()
	dialog.title = "المشاهد"
	var box := VBoxContainer.new()
	dialog.add_child(box)

	box.add_child(UITheme.dim("المشهد التجريبي:"))
	var demo := UITheme.touch_button("Vertical Slice 01", 260)
	demo.pressed.connect(func():
		dialog.hide()
		load_scene_from_path(DEMO_SCENE)
	)
	box.add_child(demo)

	box.add_child(UITheme.dim("المشاهد المحفوظة على الجهاز:"))
	var scenes := store.list_scenes()
	if scenes.is_empty():
		box.add_child(UITheme.dim("لا توجد مشاهد محفوظة بعد."))
	for meta in scenes:
		var b := UITheme.touch_button("%s  (%s)" % [String(meta["title"]), String(meta["id"])], 260)
		b.pressed.connect(func():
			dialog.hide()
			var loaded := store.load_scene(String(meta["id"]))
			if loaded.has("error"):
				_show_toast(String(loaded["error"]), true)
			else:
				load_document(loaded["data"])
				_show_toast("تم تحميل %s" % String(meta["id"]))
		)
		box.add_child(b)

	var import_btn := UITheme.touch_button("استيراد سيناريو من ملف…", 260)
	import_btn.pressed.connect(func():
		dialog.hide()
		_pick_file()
	)
	box.add_child(import_btn)

	var new_btn := UITheme.touch_button("مشهد جديد", 260)
	new_btn.pressed.connect(func():
		dialog.hide()
		_build_empty_scene()
	)
	box.add_child(new_btn)

	add_child(dialog)
	dialog.popup_centered(Vector2i(420, 520))


func _pick_file() -> void:
	var dlg := FileDialog.new()
	dlg.access = FileDialog.ACCESS_FILESYSTEM
	dlg.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dlg.filters = PackedStringArray(["*.json ; سيناريو RakanWS"])
	dlg.use_native_dialog = true
	dlg.file_selected.connect(func(path: String):
		var result := store.import_scenario(path)
		if result["ok"]:
			var loaded := store.load_scene(String(result["id"]))
			if not loaded.has("error"):
				load_document(loaded["data"])
			_show_toast("تم الاستيراد: %s" % String(result["id"]))
		else:
			_show_toast(String(result["error"]), true)
		dlg.queue_free()
	)
	dlg.canceled.connect(func(): dlg.queue_free())
	add_child(dlg)
	dlg.popup_centered_ratio(0.9)


func _show_toast(text: String, is_error: bool = false) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.add_theme_color_override("font_color", UITheme.DANGER if is_error else UITheme.OK)
	_toast.visible = true
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func(): _toast.visible = false)
