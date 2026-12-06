## Integration: drives the real SceneRuntime with the real demo scenario.
## This is the test that proves "the scene runs", not just "the data parses".
extends TestCase

var _runtime: SceneRuntime
var _registry: AssetRegistry
var _doc: SceneDocument
var _handled: Array[String] = []


func _make_runtime() -> void:
	_registry = Fixtures.make_content_registry()
	# Contract check: the shipped packs must always load in this suite.
	assert_eq(_registry.load_report().count_errors(), 0, "content packs load without errors")

	var loaded := SceneDocument.load_from_file("res://demo_scenarios/vertical_slice_01.json")
	if loaded.has("error"):
		_ann("demo scenario failed to load: %s" % String(loaded["error"]))
		assert_true(false, "demo scenario must load")
		return
	_doc = loaded["data"]
	_runtime = SceneRuntime.new()
	_handled.clear()
	_runtime.event_handled.connect(func(id): _handled.append(id))
	_ann("diag immediately before load_document")
	var report := _runtime.load_document(_doc, _registry)
	_ann("diag immediately after load_document (report null=%s)" % str(report == null))
	if report == null:
		_ann("load_document returned null (assets=%d)" % _registry.asset_count())
		assert_not_null(report, "load_document must always return a report")
		return
	if not report.is_valid():
		_ann("demo scene failed validation: %s" % report.summary().replace("\n", " | "))
	assert_valid(report, "demo scenario must validate")
	_runtime.auto_play = false


## Prints a diagnostic line as a GitHub annotation (readable via the API) and to stdout.
func _ann(text: String) -> void:
	print("::error title=IntegrationDiag::%s" % text.replace("\n", " | "))


func _dispose() -> void:
	if _runtime != null and is_instance_valid(_runtime):
		if _runtime.get_parent() != null:
			_runtime.get_parent().remove_child(_runtime)
		_runtime.free()
	_runtime = null
	_doc = null
	_registry = null


func after_each() -> void:
	_dispose()


## Advances the runtime through its public API (the same path the app and the
## future exporter use), so motion, projectiles and effect lifetimes all advance.
func _step(ms: float) -> void:
	if _runtime != null:
		_runtime.step(ms)


func test_demo_scene_loads_and_builds_instances() -> void:
	_make_runtime()
	if _runtime == null:
		return
	var ids := _runtime.instance_ids()
	assert_eq(ids.size(), _doc.instances.size(), "every instance in the document exists in the scene")
	assert_true(_runtime.instance_node("hero_tank") != null, "hero tank node exists")
	assert_true(_runtime.camera != null, "production camera exists")


func test_demo_scene_has_required_story_beats() -> void:
	_make_runtime()
	if _runtime == null:
		return
	var types: Dictionary = {}
	for ev in _doc.events:
		types[ev.type] = int(types.get(ev.type, 0)) + 1
	for required in ["move_to", "rotate_to", "camera_shot", "shoot", "spawn_effect", "play_sound", "transition"]:
		assert_true(types.has(required), "demo must contain a %s event" % required)


func test_playback_fires_every_event() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	var guard := 0
	while _runtime.playhead_ms() < _doc.duration_ms and guard < 2000:
		_step(50.0)
		guard += 1
	assert_eq(_handled.size(), _doc.events.size(), "all events handled exactly once")
	assert_eq(_runtime.timeline.pending_count(), 0, "no event left blocked by dependencies")


func test_motion_moves_the_instance() -> void:
	_make_runtime()
	if _runtime == null:
		return
	var start: Vector3 = _runtime.instance_node("hero_tank").position
	_runtime.play()
	# drive_forward starts at 1600 ms and takes 2800 ms
	for i in 110:
		_step(50.0)
	var end: Vector3 = _runtime.instance_node("hero_tank").position
	assert_true(start.distance_to(end) > 5.0, "tank travelled forward (%.2f m)" % start.distance_to(end))


func test_rotation_changes_yaw() -> void:
	_make_runtime()
	if _runtime == null:
		return
	var start_yaw: float = _runtime.instance_node("hero_tank").rotation_degrees.y
	_runtime.play()
	for i in 115:  # past turret_align at 4600 ms + 900 ms
		_step(50.0)
	var end_yaw: float = _runtime.instance_node("hero_tank").rotation_degrees.y
	assert_true(absf(end_yaw - start_yaw) > 5.0, "yaw changed by %.1f degrees" % absf(end_yaw - start_yaw))


func test_shoot_spawns_a_projectile() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	var saw_projectile := false
	for i in 400:
		_step(25.0)
		if _runtime.live_projectile_count() > 0:
			saw_projectile = true
		if _runtime.playhead_ms() > 6000:
			break
	assert_true(saw_projectile, "a projectile existed in flight after the shoot event")


func test_audio_event_does_not_crash_without_media() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	for i in 40:
		_step(50.0)
	# music/sfx events have already fired by 300 ms; reaching here means no crash
	assert_true(true, "audio events handled without the runtime crashing")


func test_pause_stops_motion_and_resume_continues() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	for i in 40:
		_step(50.0)  # ~2000 ms
	_runtime.pause()
	var frozen_pos: Vector3 = _runtime.instance_node("hero_tank").position
	# While paused the timeline refuses to advance, so motion cannot progress.
	for i in 20:
		_step(50.0)
	assert_true(_runtime.instance_node("hero_tank").position.is_equal_approx(frozen_pos), "position frozen while paused")
	_runtime.resume()
	for i in 40:
		_step(50.0)
	assert_false(_runtime.instance_node("hero_tank").position.is_equal_approx(frozen_pos), "motion resumes")


func test_stop_restores_document_positions() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	for i in 60:
		_step(50.0)
	_runtime.stop()
	for inst in _doc.instances:
		var node := _runtime.instance_node(inst.id)
		if node != null:
			assert_true(node.position.is_equal_approx(inst.position),
				"%s restored to document position" % inst.id)


func test_replay_is_deterministic() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	for i in 300:
		_step(20.0)
	var first_count := _handled.size()
	var first_pos: Vector3 = _runtime.instance_node("hero_tank").position

	_runtime.stop()
	_handled.clear()
	_runtime.play()
	for i in 300:
		_step(20.0)

	assert_eq(_handled.size(), first_count, "same number of events on replay")
	assert_true(_runtime.instance_node("hero_tank").position.is_equal_approx(first_pos),
		"same final position on replay (deterministic)")


func test_seek_forward_matches_playback_state() -> void:
	_make_runtime()
	if _runtime == null:
		return
	_runtime.play()
	_runtime.seek(6000)
	assert_true(_runtime.timeline.has_fired("e_fire_main_gun"), "seeking past the shot fires it")


func test_invalid_scene_is_refused_by_runtime() -> void:
	_registry = Fixtures.make_content_registry()
	var loaded := SceneDocument.load_from_file("res://demo_scenarios/invalid_unknown_asset.json")
	assert_false(loaded.has("error"), "negative fixture loads as JSON")
	var rt := SceneRuntime.new()
	var report := rt.load_document(loaded["data"], _registry)
	assert_false(report.is_valid(), "runtime must refuse an invalid scene")
	assert_nil_instances(rt)
	rt.free()
	rt = null


func assert_nil_instances(rt: SceneRuntime) -> void:
	assert_eq(rt.instance_ids().size(), 0, "no instances created for an invalid scene")
	assert_true(rt.document == null, "no document attached for an invalid scene")


func test_editing_writes_back_to_document() -> void:
	_make_runtime()
	if _runtime == null:
		return
	var target := Vector3(3.0, 0.45, -2.0)
	assert_true(_runtime.set_instance_position("hero_tank", target), "edit applied")
	var inst := _doc.get_instance("hero_tank")
	assert_true(inst.position.is_equal_approx(target), "document updated by the edit")
	assert_true(_runtime.instance_node("hero_tank").position.is_equal_approx(target), "node moved")
