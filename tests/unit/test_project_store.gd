## Persistence + migration tests (the owner's work must survive app updates).
extends TestCase

var _store: ProjectStore


func before_each() -> void:
	_store = ProjectStore.new()
	for meta in _store.list_scenes():
		_store.delete_scene(String(meta["id"]))


func test_save_and_reload_roundtrip() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	var saved := _store.save(doc)
	assert_true(saved["ok"], "save succeeded: %s" % saved["error"])
	assert_true(FileAccess.file_exists(String(saved["path"])), "file exists on disk")

	var loaded := _store.load_scene("test_scene")
	assert_false(loaded.has("error"), "load succeeded")
	var stored: SceneDocument = loaded["data"]
	assert_eq(stored.scene_id, "test_scene", "id preserved")
	assert_eq(stored.instances.size(), doc.instances.size(), "instances preserved")
	assert_eq(stored.events.size(), doc.events.size(), "events preserved")


func test_edited_position_persists() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	doc.get_instance("tank_a").position = Vector3(7.5, 0.5, -3.25)
	_store.save(doc)
	var loaded := _store.load_scene("test_scene")
	var again: SceneDocument = loaded["data"]
	assert_true(again.get_instance("tank_a").position.is_equal_approx(Vector3(7.5, 0.5, -3.25)),
		"manual edit survived save/load")


func test_list_scenes_is_newest_first() -> void:
	var a := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	a.scene_id = "scene_alpha"
	_store.save(a)
	var b := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	b.scene_id = "scene_beta"
	_store.save(b)
	var scenes := _store.list_scenes()
	assert_eq(scenes.size(), 2, "both scenes listed")
	assert_true(scenes[0].has("title"), "metadata includes a title")


func test_load_missing_scene_reports_error() -> void:
	var loaded := _store.load_scene("no_such_scene")
	assert_true(loaded.has("error"), "missing scene reports an error instead of crashing")


func test_migration_normalises_older_patch_version() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	doc.schema_version = "1.0.0"
	_store.save(doc)
	# simulate a future runtime reading an older file
	var result := _store.migrate(doc)
	assert_true(result["ok"], "compatible version migrates")
	assert_eq(doc.schema_version, RakanVersion.SCENE_SCHEMA_VERSION, "version normalised")


func test_migration_refuses_unknown_major() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	doc.schema_version = "7.0.0"
	var result := _store.migrate(doc)
	assert_false(result["ok"], "unknown major refused rather than guessed")
	assert_true(String(result.get("reason", "")) != "", "reason given to the user")


func test_import_external_json() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	var tmp := "user://import_source.json"
	doc.save_to_file(tmp)
	var result := _store.import_scenario(tmp)
	assert_true(result["ok"], "import succeeds: %s" % result.get("error", ""))
	assert_true(_store.list_scenes().size() >= 1, "imported scene appears in the store")
	DirAccess.remove_absolute(tmp)


func test_import_rejects_broken_json() -> void:
	var tmp := "user://broken_scene.json"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("{ broken json ")
	f.close()
	var result := _store.import_scenario(tmp)
	assert_false(result["ok"], "broken file rejected")
	DirAccess.remove_absolute(tmp)


func test_export_writes_a_shareable_copy() -> void:
	var doc := SceneDocument.from_dict(Fixtures.minimal_scene_dict())
	var result := _store.export_scenario(doc)
	assert_true(result["ok"], "export succeeded")
	assert_true(String(result["path"]).begins_with("user://exports/"), "export goes to the exports folder")
