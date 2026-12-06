extends TestCase

var _root: String = ""


func before_each() -> void:
	if _root != "":
		Fixtures.cleanup(_root)
	_root = Fixtures.make_pack_root()


func after_each() -> void:
	if _root != "":
		Fixtures.cleanup(_root)
		_root = ""


func _load() -> AssetRegistry:
	var reg := AssetRegistry.new()
	reg.load_packs(_root)
	return reg


func test_loads_all_assets_from_manifest() -> void:
	var reg := _load()
	assert_valid(reg.load_report(), "fixture pack should load cleanly")
	assert_eq(reg.asset_count(), 8, "all 8 fixture assets registered")


func test_assets_have_stable_ids_and_types() -> void:
	var reg := _load()
	var tank := reg.get_asset("vehicle.test_tank")
	assert_not_null(tank, "tank exists")
	assert_eq(tank.type, "vehicle", "type parsed")
	assert_eq(tank.display_name, "Test Tank", "display name parsed")
	assert_eq(tank.pack_id, "core_pack", "pack id attached")


func test_attachment_points_are_vectors() -> void:
	var reg := _load()
	var tank := reg.get_asset("vehicle.test_tank")
	assert_true(tank.has_attachment("muzzle"), "muzzle declared")
	assert_true(tank.attachment_world_offset("muzzle").is_equal_approx(Vector3(0.0, 0.8, 1.6)), "muzzle local offset")
	assert_false(tank.has_attachment("antenna"), "unknown attachment")


func test_ids_of_type_filters_and_sorts() -> void:
	var reg := _load()
	var effects := reg.ids_of_type("effect")
	assert_eq(effects.size(), 2, "two effects")
	assert_eq(effects[0], "effect.test_impact", "sorted by id")


func test_unknown_asset_returns_null() -> void:
	var reg := _load()
	assert_null(reg.get_asset("nope"), "unknown id")
	assert_false(reg.has("nope"), "has() false")


func test_missing_root_reports_error() -> void:
	var reg := AssetRegistry.new()
	var report := reg.load_packs("user://definitely_missing_dir_xyz")
	assert_has_error(report, "ASSET_PACK_ROOT_MISSING", "missing root reported")


func test_duplicate_id_reported() -> void:
	_find_and_break_duplicate()
	var reg := _load()
	assert_has_error(reg.load_report(), "ASSET_ID_DUPLICATE", "duplicate ids detected")


func _find_and_break_duplicate() -> void:
	# append a second pack with a colliding id
	var dir := _root + "/extra_pack"
	DirAccess.make_dir_recursive_absolute(dir)
	var manifest := {
		"manifest_version": "1.0.0",
		"pack_id": "extra_pack",
		"assets": [{"id": "vehicle.test_tank", "type": "vehicle"}],
	}
	var f := FileAccess.open(dir + "/pack.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()


func test_bad_json_reported() -> void:
	var dir := _root + "/broken_pack"
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir + "/pack.json", FileAccess.WRITE)
	f.store_string("{ this is not json ")
	f.close()
	var reg := _load()
	assert_has_error(reg.load_report(), "ASSET_PACK_BAD_JSON", "malformed manifest reported")


func test_missing_dependency_reported() -> void:
	var dir := _root + "/dep_pack"
	DirAccess.make_dir_recursive_absolute(dir)
	var manifest := {
		"manifest_version": "1.0.0",
		"pack_id": "dep_pack",
		"assets": [{"id": "prop.lonely", "type": "prop", "dependencies": ["prop.missing"]}],
	}
	var f := FileAccess.open(dir + "/pack.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(manifest))
	f.close()
	var reg := _load()
	assert_has_error(reg.load_report(), "ASSET_DEPENDENCY_MISSING", "missing dependency reported")


func test_reload_is_idempotent() -> void:
	var reg := _load()
	var first := reg.asset_count()
	reg.load_packs(_root)
	assert_eq(reg.asset_count(), first, "reload does not duplicate assets")


func test_real_content_packs_load() -> void:
	var reg := Fixtures.make_content_registry()
	assert_valid(reg.load_report(), "shipped content packs must be valid")
	assert_true(reg.asset_count() >= 8, "shipped packs contain the vertical-slice assets")
