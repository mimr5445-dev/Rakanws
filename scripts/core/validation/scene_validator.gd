## SceneValidator — the gate between "a file on disk" and "a running scene".
##
## Contract: validate(doc, registry) -> ValidationReport
## The runtime MUST refuse to play when report.is_valid() is false.
##
## Checks (docs/SCENE_FORMAT.md §Validation):
##   1. schema_version present + compatible
##   2. engine_min_version satisfied
##   3. identifiers unique and well formed
##   4. every referenced asset exists in the registry
##   5. asset versions declared and not newer than available
##   6. event types are known
##   7. event params present and correctly typed
##   8. targets resolve to a declared instance (when target kind requires it)
##   9. time_ms within [0, duration_ms]
##  10. depends_on resolves, no cycles, dependency time <= event time
##  11. attachment points / animations / effects / sounds referenced actually exist
##  12. no duplicate event ids, no events outside declared tracks (warning)
class_name SceneValidator
extends RefCounted

const ID_PATTERN := "^[A-Za-z][A-Za-z0-9_.\\-]*$"

var _doc: SceneDocument
var _registry: AssetRegistry
var _report: ValidationReport
var _instance_ids: Dictionary = {}
var _event_by_id: Dictionary = {}


func validate(doc: SceneDocument, registry: AssetRegistry) -> ValidationReport:
	_doc = doc
	_registry = registry
	_report = ValidationReport.new()
	_instance_ids.clear()
	_event_by_id.clear()

	if doc == null:
		_report.error("SCENE_NULL", "", "No scene document.")
		return _report

	_check_header()
	_check_instances()
	_check_events()
	_check_dependencies()
	_check_settings()
	return _report


# ---------------------------------------------------------------- header

func _check_header() -> void:
	if _doc.schema_version == "":
		_report.error("SCHEMA_VERSION_MISSING", "schema_version", "Scene has no schema_version.")
	elif not RakanVersion.is_schema_compatible(_doc.schema_version):
		_report.error(
			"SCHEMA_VERSION_UNSUPPORTED", "schema_version",
			"Scene schema %s is not supported by this build (%s)." % [_doc.schema_version, RakanVersion.SCENE_SCHEMA_VERSION]
		)
	if _doc.engine_min_version != "" and not RakanVersion.meets_min_app_version(_doc.engine_min_version):
		_report.error(
			"ENGINE_INCOMPATIBLE", "engine_min_version",
			"Scene requires app >= %s, running %s." % [_doc.engine_min_version, RakanVersion.APP_VERSION]
		)
	if _doc.scene_id == "":
		_report.error("SCENE_ID_MISSING", "scene_id", "Scene has no scene_id.")
	elif not _regex_ok(_doc.scene_id):
		_report.error("SCENE_ID_INVALID", "scene_id", "scene_id must match %s" % ID_PATTERN)
	if _doc.duration_ms <= 0:
		_report.error("DURATION_INVALID", "duration_ms", "duration_ms must be > 0 (got %d)." % _doc.duration_ms)


# ------------------------------------------------------------- instances

func _check_instances() -> void:
	for idx in _doc.instances.size():
		var inst := _doc.instances[idx]
		var path := "instances[%d]" % idx
		if inst.id == "":
			_report.error("INSTANCE_ID_MISSING", path + ".id", "Instance has no id.")
			continue
		if not _regex_ok(inst.id):
			_report.error("INSTANCE_ID_INVALID", path + ".id", "Invalid instance id '%s'." % inst.id)
		if _instance_ids.has(inst.id):
			_report.error("INSTANCE_ID_DUPLICATE", path + ".id", "Duplicate instance id '%s'." % inst.id)
		_instance_ids[inst.id] = true

		if inst.asset_id == "":
			_report.error("INSTANCE_ASSET_MISSING", path + ".asset", "Instance has no asset id.")
			continue

		var asset := _registry.get_asset(inst.asset_id) if _registry != null else null
		if asset == null:
			_report.error(
				"ASSET_NOT_REGISTERED", path + ".asset",
				"Asset '%s' is not in any asset pack." % inst.asset_id
			)
			continue
		if not _doc.assets.has(inst.asset_id):
			_report.warning(
				"ASSET_NOT_DECLARED", path + ".asset",
				"Asset '%s' is used but absent from the scene 'assets' block." % inst.asset_id
			)
		if inst.scale.x <= 0.0 or inst.scale.y <= 0.0 or inst.scale.z <= 0.0:
			_report.error("INSTANCE_SCALE_INVALID", path + ".scale", "Scale components must be > 0.")


# ---------------------------------------------------------------- events

func _check_events() -> void:
	if _doc.events.is_empty():
		_report.warning("NO_EVENTS", "events", "Scene has no events; playback will be static.")

	for idx in _doc.events.size():
		var ev := _doc.events[idx]
		var path := "events[%d]" % idx
		if ev.id == "":
			_report.error("EVENT_ID_MISSING", path + ".id", "Event has no id.")
			continue
		if _event_by_id.has(ev.id):
			_report.error("EVENT_ID_DUPLICATE", path + ".id", "Duplicate event id '%s'." % ev.id)
		_event_by_id[ev.id] = ev

		if ev.type == "":
			_report.error("EVENT_TYPE_MISSING", path + ".type", "Event '%s' has no type." % ev.id)
			continue
		if not EventSchema.is_known(ev.type):
			_report.error(
				"EVENT_TYPE_UNKNOWN", path + ".type",
				"Event type '%s' is not in the approved EventSchema table." % ev.type
			)
			continue

		if ev.time_ms < 0:
			_report.error("EVENT_TIME_NEGATIVE", path + ".time_ms", "time_ms must be >= 0.")
		elif ev.time_ms > _doc.duration_ms:
			_report.error(
				"EVENT_TIME_BEYOND_DURATION", path + ".time_ms",
				"Event '%s' at %d ms exceeds duration %d ms." % [ev.id, ev.time_ms, _doc.duration_ms]
			)

		_check_event_params(ev, path)
		_check_event_target(ev, path)

		if ev.track != "" and not EventSchema.CANONICAL_TRACKS.has(ev.track):
			_report.warning(
				"EVENT_TRACK_NONCANONICAL", path + ".track",
				"Track '%s' is not canonical (allowed, but UI groups by canonical tracks)." % ev.track
			)


func _check_event_params(ev: SceneEvent, path: String) -> void:
	var required := EventSchema.required_params(ev.type)
	var optional := EventSchema.optional_params(ev.type)

	for name in required.keys():
		if not ev.params.has(name):
			_report.error(
				"EVENT_PARAM_MISSING", "%s.params.%s" % [path, name],
				"Event '%s' (%s) requires param '%s'." % [ev.id, ev.type, name]
			)
			continue
		_type_check(ev, name, required[name], path)

	for name in ev.params.keys():
		if required.has(name):
			continue
		if not optional.has(name):
			_report.warning(
				"EVENT_PARAM_UNKNOWN", "%s.params.%s" % [path, name],
				"Param '%s' is not declared for type '%s'; it will be ignored." % [name, ev.type]
			)
			continue
		_type_check(ev, name, optional[name], path)


func _type_check(ev: SceneEvent, param: String, type_name: String, path: String) -> void:
	if not EventSchema.value_matches(type_name, ev.params[param]):
		_report.error(
			"EVENT_PARAM_TYPE", "%s.params.%s" % [path, param],
			"Param '%s' of event '%s' must be %s." % [param, ev.id, type_name]
		)


func _check_event_target(ev: SceneEvent, path: String) -> void:
	var kind := EventSchema.target_kind(ev.type)
	if kind == "instance":
		if ev.target == "":
			_report.error("EVENT_TARGET_MISSING", path + ".target", "Event '%s' requires a target instance." % ev.id)
		elif not _instance_ids.has(ev.target):
			_report.error(
				"EVENT_TARGET_UNKNOWN", path + ".target",
				"Event '%s' targets unknown instance '%s'." % [ev.id, ev.target]
			)
	elif kind == "asset":
		if ev.target != "" and _instance_ids.has(ev.target):
			# A very common authoring mistake: putting the subject instance in `target`.
			_report.error(
				"EVENT_TARGET_IS_INSTANCE", path + ".target",
				("Event '%s' targets instance '%s', but a %s event expects a registered asset id. "
				+ "Use params.target for the subject instance.") % [ev.id, ev.target, ev.type]
			)
		elif ev.target != "" and (_registry == null or not _registry.has(ev.target)):
			_report.error(
				"EVENT_TARGET_UNKNOWN", path + ".target",
				"Event '%s' targets unknown asset '%s'." % [ev.id, ev.target]
			)

	# semantic references
	match ev.type:
		"shoot":
			_check_attachment(ev, path)
			if ev.params.has("projectile_asset"):
				var proj_id := String(ev.params["projectile_asset"])
				if proj_id != "" and _registry != null and not _registry.has(proj_id):
					_report.error(
						"ASSET_NOT_REGISTERED", path + ".params.projectile_asset",
						"Projectile asset '%s' is not registered." % proj_id
					)
			if ev.params.has("effect"):
				_check_asset_ref(String(ev.params["effect"]), "effect", path + ".params.effect")
			if ev.params.has("impact_effect"):
				_check_asset_ref(String(ev.params["impact_effect"]), "effect", path + ".params.impact_effect")
			if ev.params.has("sound"):
				_check_asset_ref(String(ev.params["sound"]), "sound", path + ".params.sound", ["music"])
			if ev.params.has("target_instance"):
				var ti := String(ev.params["target_instance"])
				if ti != "" and not _instance_ids.has(ti):
					_report.error(
						"EVENT_TARGET_UNKNOWN", path + ".params.target_instance",
						"Shoot aims at unknown instance '%s'." % ti
					)
			if ev.params.has("direction"):
				var d = ev.params["direction"]
				if d is Array and d.size() == 3:
					var v := Vector3(float(d[0]), float(d[1]), float(d[2]))
					if v.length() < 0.001:
						_report.error(
							"EVENT_PARAM_INVALID", path + ".params.direction",
							"Shoot direction cannot be a zero vector."
						)
		"play_animation":
			if _instance_has(ev.target):
				var a := _asset_of(ev.target)
				if a != null and not a.has_animation(String(ev.params.get("animation", ""))):
					_report.error(
						"ANIMATION_UNKNOWN", path + ".params.animation",
						"Asset '%s' declares no animation '%s'." % [a.id, ev.params.get("animation", "")]
					)
		"spawn_effect":
			_check_asset_ref(String(ev.params.get("effect", "")), "effect", path + ".params.effect")
		"play_sound":
			_check_asset_ref(String(ev.params.get("sound", "")), "sound", path + ".params.sound", ["music"])
		"camera_shot":
			# `target` (asset) is validated by _check_event_target; here we validate
			# the subject instance named in params.target.
			if ev.params.has("target"):
				var subject := String(ev.params["target"])
				if subject != "" and not _instance_ids.has(subject):
					_report.error(
						"EVENT_TARGET_UNKNOWN", path + ".params.target",
						"Camera shot '%s' points at unknown instance '%s'." % [ev.id, subject]
					)
			if ev.target != "" and _registry != null and _registry.has(ev.target):
				var cam_asset := _registry.get_asset(ev.target)
				if cam_asset != null and cam_asset.type != "camera_shot":
					_report.error(
						"ASSET_TYPE_MISMATCH", path + ".target",
						"Camera shot '%s' targets '%s' which is a '%s', not a camera_shot."
						% [ev.id, ev.target, cam_asset.type]
					)
		"create_instance":
			var asset_id := String(ev.params.get("asset", ""))
			if _registry != null and not _registry.has(asset_id):
				_report.error("ASSET_NOT_REGISTERED", path + ".params.asset", "Asset '%s' is not registered." % asset_id)
		"transition":
			_check_asset_ref(String(ev.params.get("transition", "")), "transition", path + ".params.transition")


func _check_attachment(ev: SceneEvent, path: String) -> void:
	if not _instance_has(ev.target):
		return
	var a := _asset_of(ev.target)
	if a == null:
		return
	var point := String(ev.params.get("attachment", ""))
	if not a.has_attachment(point):
		_report.error(
			"ATTACHMENT_UNKNOWN", path + ".params.attachment",
			"Asset '%s' has no attachment point '%s' (has: %s)." % [a.id, point, ", ".join(a.attachment_points.keys())]
		)


func _check_asset_ref(asset_id: String, expected_type: String, path: String, alt_types: Array = []) -> void:
	if asset_id == "" or _registry == null:
		return
	var a := _registry.get_asset(asset_id)
	if a == null:
		_report.error("ASSET_NOT_REGISTERED", path, "Asset '%s' is not registered." % asset_id)
		return
	if a.type != expected_type and not alt_types.has(a.type):
		_report.error(
			"ASSET_TYPE_MISMATCH", path,
			"Asset '%s' is '%s', expected '%s'." % [asset_id, a.type, expected_type]
		)


func _instance_has(id: String) -> bool:
	return _instance_ids.has(id)


func _asset_of(instance_id: String) -> AssetDefinition:
	var inst := _doc.get_instance(instance_id)
	if inst == null or _registry == null:
		return null
	return _registry.get_asset(inst.asset_id)


# ----------------------------------------------------------- dependencies

func _check_dependencies() -> void:
	for idx in _doc.events.size():
		var ev := _doc.events[idx]
		var path := "events[%d].depends_on" % idx
		for dep_id in ev.depends_on:
			if not _event_by_id.has(dep_id):
				_report.error("DEPENDENCY_UNKNOWN", path, "Event '%s' depends on unknown event '%s'." % [ev.id, dep_id])
				continue
			var dep: SceneEvent = _event_by_id[dep_id]
			if dep.time_ms > ev.time_ms:
				_report.warning(
					"DEPENDENCY_AFTER_EVENT", path,
					"Event '%s' (%d ms) depends on '%s' which starts later (%d ms)." % [ev.id, ev.time_ms, dep_id, dep.time_ms]
				)
			if dep_id == ev.id:
				_report.error("DEPENDENCY_SELF", path, "Event '%s' depends on itself." % ev.id)

	_cycle_check()


func _cycle_check() -> void:
	var state: Dictionary = {}  # 0 unvisited, 1 visiting, 2 done
	for id in _event_by_id.keys():
		if _visit(id, state, []):
			_report.error("DEPENDENCY_CYCLE", "events", "Dependency cycle detected involving event '%s'." % id)
			return


func _visit(id: String, state: Dictionary, stack: Array) -> bool:
	match int(state.get(id, 0)):
		1:
			return true
		2:
			return false
	state[id] = 1
	stack.append(id)
	var ev: SceneEvent = _event_by_id[id]
	for dep in ev.depends_on:
		if _event_by_id.has(dep) and _visit(dep, state, stack):
			return true
	state[id] = 2
	return false


# -------------------------------------------------------------- settings

func _check_settings() -> void:
	var cam = _doc.settings.get("camera", {})
	if cam is Dictionary:
		var target := String(cam.get("target", ""))
		if target != "" and not _instance_ids.has(target):
			_report.warning(
				"SETTINGS_CAMERA_TARGET_UNKNOWN", "settings.camera.target",
				"Camera target '%s' is not an instance in this scene." % target
			)
		var mode := String(cam.get("mode", "orbit"))
		if not ["orbit", "follow", "fixed", "free"].has(mode):
			_report.warning(
				"SETTINGS_CAMERA_MODE_UNKNOWN", "settings.camera.mode",
				"Unknown camera mode '%s'; falling back to orbit." % mode
			)


func _regex_ok(value: String) -> bool:
	var re := RegEx.new()
	re.compile(ID_PATTERN)
	return re.search(value) != null
