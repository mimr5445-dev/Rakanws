## Scenario-contract tests: format round-trips, schema/registry consistency,
## and the negative cases the mission explicitly requires.
extends TestCase


func test_demo_scenario_is_valid_against_shipped_assets() -> void:
	var reg := Fixtures.make_content_registry()
	var loaded := SceneDocument.load_from_file("res://demo_scenarios/vertical_slice_01.json")
	assert_false(loaded.has("error"), "demo loads")
	var report := SceneValidator.new().validate(loaded["data"], reg)
	assert_valid(report, "demo must validate: %s" % report.summary())


func test_negative_scenario_is_rejected() -> void:
	var reg := Fixtures.make_content_registry()
	var loaded := SceneDocument.load_from_file("res://demo_scenarios/invalid_unknown_asset.json")
	assert_false(loaded.has("error"), "negative fixture loads as JSON")
	var report := SceneValidator.new().validate(loaded["data"], reg)
	assert_false(report.is_valid(), "negative fixture must fail validation")
	assert_has_error(report, "ASSET_NOT_REGISTERED", "unknown asset is the failure reason")


func test_scene_roundtrip_preserves_everything() -> void:
	var reg := Fixtures.make_content_registry()
	var loaded := SceneDocument.load_from_file("res://demo_scenarios/vertical_slice_01.json")
	var original: SceneDocument = loaded["data"]
	var as_dict := original.to_dict()
	var rebuilt := SceneDocument.from_dict(as_dict)

	assert_eq(rebuilt.scene_id, original.scene_id, "scene id")
	assert_eq(rebuilt.duration_ms, original.duration_ms, "duration")
	assert_eq(rebuilt.instances.size(), original.instances.size(), "instance count")
	assert_eq(rebuilt.events.size(), original.events.size(), "event count")
	assert_valid(SceneValidator.new().validate(rebuilt, reg), "round-tripped scene still validates")

	for i in original.instances.size():
		assert_eq(rebuilt.instances[i].id, original.instances[i].id, "instance id order preserved")
		assert_true(rebuilt.instances[i].position.is_equal_approx(original.instances[i].position), "position preserved")
	for i in original.events.size():
		assert_eq(rebuilt.events[i].id, original.events[i].id, "event id order preserved")
		assert_eq(rebuilt.events[i].type, original.events[i].type, "event type preserved")
		assert_eq(rebuilt.events[i].time_ms, original.events[i].time_ms, "event time preserved")


func test_unknown_top_level_blocks_are_preserved() -> void:
	var dict := Fixtures.minimal_scene_dict()
	dict["audio"] = {"master_db": -3.0, "buses": ["Master", "SFX"]}
	dict["tracks"] = [{"id": "camera", "label": "Camera"}]
	var doc := SceneDocument.from_dict(dict)
	var out := doc.to_dict()
	assert_true(out.has("audio"), "unmodelled block survives a load/save cycle")
	assert_true(out.has("tracks"), "tracks block survives a load/save cycle")
	assert_eq(out["audio"]["master_db"], -3.0, "audio contents untouched")


func test_every_declared_asset_exists() -> void:
	var reg := Fixtures.make_content_registry()
	var loaded := SceneDocument.load_from_file("res://demo_scenarios/vertical_slice_01.json")
	var doc: SceneDocument = loaded["data"]
	for asset_id in doc.assets.keys():
		assert_true(reg.has(String(asset_id)), "declared asset exists: %s" % asset_id)


func test_every_registered_asset_has_a_valid_type() -> void:
	var reg := Fixtures.make_content_registry()
	for asset in reg.all():
		assert_true(AssetDefinition.KNOWN_TYPES.has(asset.type), "%s has a known type" % asset.id)
		assert_ne(asset.display_name, "", "%s has a display name" % asset.id)


func test_sound_assets_point_at_real_files() -> void:
	var reg := Fixtures.make_content_registry()
	for asset in reg.all():
		if asset.type in ["sound", "music"]:
			assert_ne(asset.media_path, "", "%s declares a media path" % asset.id)
			assert_true(ResourceLoader.exists(asset.media_path),
				"%s media exists: %s" % [asset.id, asset.media_path])


func test_camera_shots_declare_runnable_animations() -> void:
	var reg := Fixtures.make_content_registry()
	for asset in reg.all():
		if asset.type == "camera_shot":
			assert_true(asset.animations.has("run"), "%s declares a 'run' animation" % asset.id)
			var anim: Dictionary = asset.animations["run"]
			assert_true(anim.has("mode"), "%s animation has a mode" % asset.id)


func test_event_schema_and_documentation_agree() -> void:
	# The schema file is the contract exposed to external tooling; the code table
	# is the executable truth. They must not drift.
	var f := FileAccess.open("res://schemas/scenarios/scene.schema.json", FileAccess.READ)
	assert_not_null(f, "schema file readable")
	if f == null:
		return
	var json := JSON.new()
	assert_eq(json.parse(f.get_as_text()), OK, "schema is valid JSON")
	f.close()
	var schema_text := JSON.stringify(json.data)
	for type_name in EventSchema.known_types():
		assert_true(schema_text.contains("\"%s\"" % type_name),
			"schema lists event type '%s'" % type_name)


func test_schema_version_constants_are_consistent() -> void:
	assert_true(RakanVersion.is_schema_compatible(RakanVersion.SCENE_SCHEMA_VERSION),
		"runtime accepts its own schema version")
	assert_false(RakanVersion.is_schema_compatible("2.0.0"), "runtime rejects a future major")
	assert_true(RakanVersion.meets_min_app_version(RakanVersion.APP_VERSION), "app meets its own version")


func test_pack_manifests_are_wellformed() -> void:
	var reg := Fixtures.make_content_registry()
	assert_valid(reg.load_report(), "all shipped packs load without errors")
	assert_true(reg.pack_ids().size() >= 3, "at least three shippable packs exist")
