extends TestCase


func _validate_with(mutate: Callable) -> ValidationReport:
	var reg := Fixtures.make_registry()
	var dict := Fixtures.minimal_scene_dict()
	mutate.call(dict)
	var doc := SceneDocument.from_dict(dict)
	return SceneValidator.new().validate(doc, reg)


func test_valid_minimal_scene_passes() -> void:
	var report := _validate_with(func(_d): pass)
	assert_valid(report, "minimal scene should be valid")


func test_missing_schema_version_rejected() -> void:
	var report := _validate_with(func(d): d.erase("schema_version"))
	assert_has_error(report, "SCHEMA_VERSION_MISSING", "schema_version is mandatory")


func test_unsupported_schema_major_rejected() -> void:
	var report := _validate_with(func(d): d["schema_version"] = "9.0.0")
	assert_has_error(report, "SCHEMA_VERSION_UNSUPPORTED", "major mismatch must be refused")


func test_newer_minor_schema_rejected() -> void:
	var report := _validate_with(func(d): d["schema_version"] = "1.7.0")
	assert_has_error(report, "SCHEMA_VERSION_UNSUPPORTED", "runtime cannot execute a newer minor")


func test_patch_bump_accepted() -> void:
	var report := _validate_with(func(d): d["schema_version"] = "1.0.9")
	assert_valid(report, "patch-level differences are compatible")


func test_zero_duration_rejected() -> void:
	var report := _validate_with(func(d): d["duration_ms"] = 0)
	assert_has_error(report, "DURATION_INVALID", "duration must be > 0")


func test_unregistered_asset_detected() -> void:
	var report := _validate_with(func(d):
		d["instances"][0]["asset"] = "vehicle.does_not_exist"
	)
	assert_has_error(report, "ASSET_NOT_REGISTERED", "unknown asset id must be rejected")


func test_unknown_event_type_detected() -> void:
	var report := _validate_with(func(d):
		d["events"].append({"id": "e2", "type": "run_arbitrary_code", "time_ms": 900, "params": {"code": "print(1)"}})
	)
	assert_has_error(report, "EVENT_TYPE_UNKNOWN", "free-form event types must be refused")


func test_missing_required_param_detected() -> void:
	var report := _validate_with(func(d):
		d["events"][0]["params"] = {"duration_ms": 100}
	)
	assert_has_error(report, "EVENT_PARAM_MISSING", "move_to needs position")


func test_wrong_param_type_detected() -> void:
	var report := _validate_with(func(d):
		d["events"][0]["params"]["position"] = "far away"
	)
	assert_has_error(report, "EVENT_PARAM_TYPE", "position must be vec3")


func test_event_beyond_duration_detected() -> void:
	var report := _validate_with(func(d):
		d["events"][0]["time_ms"] = 99999
	)
	assert_has_error(report, "EVENT_TIME_BEYOND_DURATION", "event after scene end must fail")


func test_negative_time_detected() -> void:
	var report := _validate_with(func(d): d["events"][0]["time_ms"] = -10)
	assert_has_error(report, "EVENT_TIME_NEGATIVE", "negative time must fail")


func test_unknown_target_detected() -> void:
	var report := _validate_with(func(d): d["events"][0]["target"] = "ghost")
	assert_has_error(report, "EVENT_TARGET_UNKNOWN", "target must resolve to an instance")


func test_missing_target_detected() -> void:
	var report := _validate_with(func(d): d["events"][0].erase("target"))
	assert_has_error(report, "EVENT_TARGET_MISSING", "instance-targeted events need a target")


func test_duplicate_instance_id_detected() -> void:
	var report := _validate_with(func(d):
		d["instances"].append({"id": "tank_a", "asset": "vehicle.test_tank", "position": [1, 0, 1]})
	)
	assert_has_error(report, "INSTANCE_ID_DUPLICATE", "instance ids must be unique")


func test_duplicate_event_id_detected() -> void:
	var report := _validate_with(func(d):
		d["events"].append({"id": "e1", "type": "wait", "time_ms": 1000, "params": {}})
	)
	assert_has_error(report, "EVENT_ID_DUPLICATE", "event ids must be unique")


func test_unknown_dependency_detected() -> void:
	var report := _validate_with(func(d): d["events"][0]["depends_on"] = ["nope"])
	assert_has_error(report, "DEPENDENCY_UNKNOWN", "dependency must exist")


func test_dependency_cycle_detected() -> void:
	var report := _validate_with(func(d):
		d["events"][0]["depends_on"] = ["e2"]
		d["events"].append({"id": "e2", "type": "wait", "time_ms": 800, "depends_on": ["e1"], "params": {}})
	)
	assert_has_error(report, "DEPENDENCY_CYCLE", "cycles must be detected")


func test_self_dependency_detected() -> void:
	var report := _validate_with(func(d): d["events"][0]["depends_on"] = ["e1"])
	assert_has_error(report, "DEPENDENCY_SELF", "self dependency must fail")


func test_unknown_attachment_detected() -> void:
	var report := _validate_with(func(d):
		d["events"].append({
			"id": "shot", "type": "shoot", "time_ms": 1000, "target": "tank_a",
			"params": {"attachment": "wing_tip", "speed_mps": 40.0},
		})
	)
	assert_has_error(report, "ATTACHMENT_UNKNOWN", "attachment must exist on the asset")


func test_unknown_animation_detected() -> void:
	var report := _validate_with(func(d):
		d["events"].append({
			"id": "anim", "type": "play_animation", "time_ms": 800, "target": "tank_a",
			"params": {"animation": "backflip"},
		})
	)
	assert_has_error(report, "ANIMATION_UNKNOWN", "animation must be declared by the asset")


func test_effect_type_mismatch_detected() -> void:
	var report := _validate_with(func(d):
		d["events"].append({
			"id": "fx", "type": "spawn_effect", "time_ms": 500,
			"params": {"effect": "vehicle.test_tank", "position": [0, 0, 0]},
		})
	)
	assert_has_error(report, "ASSET_TYPE_MISMATCH", "effect slot must receive an effect asset")


func test_engine_min_version_enforced() -> void:
	var report := _validate_with(func(d): d["engine_min_version"] = "99.0.0")
	assert_has_error(report, "ENGINE_INCOMPATIBLE", "scene requiring a future app must be refused")


func test_unknown_param_only_warns() -> void:
	var report := _validate_with(func(d): d["events"][0]["params"]["teleport"] = true)
	assert_valid(report, "unknown params warn but do not block")
	assert_true(report.count_warnings() > 0, "should produce a warning")
