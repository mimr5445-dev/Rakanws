## App — the root controller of RakanWS on Android.
##
## Owns: asset registry lifetime, scene file selection, and the switch between the
## STUDIO (edit/play a scene) and the DIAGNOSTICS screen (device/perf/self-test).
## Nothing here knows about specific assets or scene content.
extends Control

const SCENE_STUDIO := "res://scenes/studio/studio_screen.tscn"
const SCENE_DIAGNOSTICS := "res://scenes/app/diagnostics_screen.tscn"

var registry: AssetRegistry

var _router: MarginContainer
var _current_screen: Node = null
var _boot_panel: PanelContainer


func _ready() -> void:
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	theme = UITheme.get_theme()
	AppState.diagnostics_requested.connect(show_diagnostics)
	CrashLog.record("event", "App._ready")
	_build_boot_ui()
	_boot()


func _build_boot_ui() -> void:
	_router = MarginContainer.new()
	_router.name = "Router"
	_router.set_anchors_preset(Control.PRESET_FULL_RECT)
	_router.add_theme_constant_override("margin_left", 0)
	_router.add_theme_constant_override("margin_right", 0)
	_router.add_theme_constant_override("margin_top", 0)
	_router.add_theme_constant_override("margin_bottom", 0)
	add_child(_router)

	_boot_panel = PanelContainer.new()
	_boot_panel.set_anchors_preset(Control.PRESET_CENTER)
	var box := VBoxContainer.new()
	box.add_child(UITheme.heading("RakanWS"))
	var sub := UITheme.dim("جارٍ تحميل مكتبات الأصول…")
	box.add_child(sub)
	_boot_panel.add_child(box)
	_boot_panel.visible = true
	_router.add_child(_boot_panel)


func _boot() -> void:
	registry = AssetRegistry.new()
	var report := registry.load_packs()

	var lines: Array[String] = []
	lines.append("الأصول: %d في %d حزمة" % [registry.asset_count(), registry.pack_ids().size()])
	if report.count_errors() > 0:
		lines.append("أخطاء الحزم: %d" % report.count_errors())
	if report.count_warnings() > 0:
		lines.append("تحذيرات: %d" % report.count_warnings())
	print("[App] asset packs loaded: %d assets, %d errors, %d warnings"
		% [registry.asset_count(), report.count_errors(), report.count_warnings()])
	if report.count_errors() > 0:
		printerr(report.summary())

	# Persist the load report for the diagnostics screen.
	AppState.registry_report = report
	AppState.registry = registry

	_boot_panel.queue_free()
	show_studio()


func show_studio(scene_path: String = "") -> void:
	CrashLog.record("route", "studio scene_path='%s'" % scene_path)
	var packed: PackedScene = load(SCENE_STUDIO)
	var screen := packed.instantiate()
	screen.set("registry", registry)
	if scene_path != "":
		screen.set("initial_scene_path", scene_path)
	_swap(screen)


func show_diagnostics() -> void:
	CrashLog.record("route", "diagnostics")
	var packed: PackedScene = load(SCENE_DIAGNOSTICS)
	var screen := packed.instantiate()
	screen.set("registry", registry)
	screen.set("on_back", Callable(self, "show_studio"))
	_swap(screen)


func _swap(screen: Node) -> void:
	if _current_screen != null and is_instance_valid(_current_screen):
		_current_screen.queue_free()
	_current_screen = screen
	_router.add_child(screen)
	if screen is Control:
		(screen as Control).set_anchors_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# Android back: return from diagnostics to studio before quitting.
		if _current_screen != null and _current_screen.name == "DiagnosticsScreen":
			show_studio()
