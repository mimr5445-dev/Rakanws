## Standalone scene pre-flight: validates every demo scenario in plain GDScript.
##
##   godot --headless --path . --script tools/build/validate_scenes.gd
##
## Why this exists: `tests/run_tests.gd` extends SceneTree, which makes autoloads
## unavailable; and `SceneRuntime` needs a frame loop for a full run. This script
## proves the data path (JSON -> SceneDocument -> SceneValidator -> AssetRegistry)
## in CI *before* any window or test tree is involved. Exit code 0 = all valid.
extends SceneTree

const SCENARIO_DIR := "res://demo_scenarios"
const MUST_FAIL_PREFIX := "invalid_"

var _checked := 0
var _failed := 0


## GitHub Actions annotations: stderr/stdout alone is unreadable through the API
## when the raw log host is unreachable, so failures are emitted as ::error::.
func _ann_error(msg: String) -> void:
	# Unique titles keep every annotation visible (GitHub dedupes identical ones).
	print("::error title=PreFlight %d::%s" % [_checked, msg.replace("\n", " | ")])


func _ann_notice(msg: String) -> void:
	print("::notice::%s" % msg.replace("\n", " | "))


## Runs before the tree is processed. Data-only work (JSON + registry + validator),
## so it is safe and fast, and the exit code reflects the result.
func _init() -> void:
	print("\n── RakanWS scene pre-flight ──────────────────────────")

	_ann_notice("stage: loading asset packs")
	var registry := AssetRegistry.new()
	var load_report := registry.load_packs()
	print("Asset packs: %d assets from %d pack(s), %d error(s), %d warning(s)"
		% [registry.asset_count(), registry.pack_ids().size(),
		   load_report.count_errors(), load_report.count_warnings()])
	if load_report.count_errors() > 0:
		for issue in load_report.issues:
			if issue["severity"] == "error":
				_ann_error("pack: %s — %s (%s)" % [issue["code"], issue["message"], issue["path"]])
		_failed += 1
	_ann_notice("stage: packs done (%d assets)" % registry.asset_count())

	var dir := DirAccess.open(SCENARIO_DIR)
	if dir == null:
		_ann_error("cannot open %s" % SCENARIO_DIR)
		quit(2)
		return
	_ann_notice("stage: scanning %s" % SCENARIO_DIR)

	var files: Array[String] = []
	for f in dir.get_files():
		if f.ends_with(".json"):
			files.append(f)
	files.sort()

	for file_name in files:
		var path := "%s/%s" % [SCENARIO_DIR, file_name]
		_ann_notice("stage: checking %s" % file_name)
		var must_fail := file_name.begins_with(MUST_FAIL_PREFIX)
		_check_scene(path, registry, must_fail)

	print("──────────────────────────────────────────────────────")
	print("Scenes: %d · failures: %d" % [_checked, _failed])
	var result := "PASS" if _failed == 0 else "FAIL"
	print("RESULT: %s" % result)
	print("::notice title=PreFlightResult::RESULT=%s scenes=%d failures=%d" % [result, _checked, _failed])
	quit(0 if _failed == 0 else 1)


func _check_scene(path: String, registry: AssetRegistry, must_fail: bool) -> void:
	_checked += 1
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_ann_error("cannot read %s" % path)
		_failed += 1
		return
	var text := f.get_as_text()
	f.close()
	var parsed := _parse_document(text)

	if parsed.has("error"):
		if must_fail:
			print("  ok %s rejected as expected (unparseable)" % path.get_file())
		else:
			_ann_error("%s: %s" % [path.get_file(), String(parsed["error"])])
			_failed += 1
		return

	var doc: SceneDocument = parsed["data"]
	var report := SceneValidator.new().validate(doc, registry)

	if must_fail:
		if report.is_valid():
			_ann_error("%s was supposed to be rejected but validated cleanly" % path.get_file())
			_failed += 1
		else:
			print("  ok %s correctly rejected (%d error(s)): %s"
				% [path.get_file(), report.count_errors(), report.first_error_code()])
		return

	if report.is_valid():
		print("  ok %s valid — %d instances, %d events, %d ms"
			% [path.get_file(), doc.instances.size(), doc.events.size(), doc.duration_ms])
	else:
		for issue in report.issues:
			if issue["severity"] == "error":
				_ann_error("%s: %s — %s (%s)"
					% [path.get_file(), issue["code"], issue["message"], issue["path"]])
		_failed += 1


## Parses a scene file with plain GDScript — no SceneTree, no nodes, no autoloads.
func _parse_document(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"error": "JSON parse error line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if not (json.data is Dictionary):
		return {"error": "Scene JSON root must be an object."}
	return {"data": SceneDocument.from_dict(json.data)}
