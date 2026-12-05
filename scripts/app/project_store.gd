## ProjectStore — persistent scene storage on the device, plus schema migration hooks.
##
## Location: user://projects/<scene_id>.json  (Android: the app's private files dir)
## Contract:
##   list_scenes() -> Array[Dictionary]  { id, title, path, modified_unix, schema_version }
##   save(doc) -> { ok: bool, path: String, error: String }
##   load(scene_id) -> Dictionary        { data: SceneDocument } | { error: String }
##   import_scenario(source_path) -> ... copies an external .json into user://projects
##   export_scenario(doc, dest_dir) -> ... writes a shareable .json
##
## Migration: when a scene was saved with an older schema, `load` runs
## migrate() and records what it did, so nothing is silently altered.
class_name ProjectStore
extends RefCounted

const ROOT := "user://projects"
const SCHEMA_FIELD := "schema_version"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ROOT)


func list_scenes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(ROOT)
	if dir == null:
		return out
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var path := "%s/%s" % [ROOT, f]
		var meta := _peek(path)
		out.append({
			"id": f.get_basename(),
			"title": String(meta.get("title", f.get_basename())),
			"path": path,
			"modified_unix": int(FileAccess.get_modified_time(path)),
			"schema_version": String(meta.get(SCHEMA_FIELD, "")),
			"duration_ms": int(meta.get("duration_ms", 0)),
		})
	out.sort_custom(func(a, b): return int(a["modified_unix"]) > int(b["modified_unix"]))
	return out


func save(doc: SceneDocument) -> Dictionary:
	if doc == null or doc.scene_id == "":
		return {"ok": false, "path": "", "error": "لا يوجد مشهد صالح للحفظ."}
	var path := "%s/%s.json" % [ROOT, _safe(doc.scene_id)]
	var err := doc.save_to_file(path)
	if err != OK:
		return {"ok": false, "path": path, "error": "فشل الحفظ (رمز %d)." % err}
	return {"ok": true, "path": path, "error": ""}


func load_scene(scene_id: String) -> Dictionary:
	var path := "%s/%s.json" % [ROOT, _safe(scene_id)]
	var result := SceneDocument.load_from_file(path)
	if result.has("error"):
		return result
	var doc: SceneDocument = result["data"]
	var migration := migrate(doc)
	if not bool(migration.get("ok", true)):
		return {"error": "فشل ترحيل المشهد: %s" % String(migration.get("reason", ""))}
	return {"data": doc, "migration": migration}


## Migrates a document in place when its schema is older than the runtime.
## Returns { ok, from, to, actions: Array[String] }
func migrate(doc: SceneDocument) -> Dictionary:
	var from := doc.schema_version
	var actions: Array[String] = []

	if from == "":
		doc.schema_version = RakanVersion.SCENE_SCHEMA_VERSION
		actions.append("missing schema_version -> assumed %s" % doc.schema_version)
		return {"ok": true, "from": from, "to": doc.schema_version, "actions": actions}

	if RakanVersion.is_schema_compatible(from):
		if from != RakanVersion.SCENE_SCHEMA_VERSION:
			doc.schema_version = RakanVersion.SCENE_SCHEMA_VERSION
			actions.append("normalised %s -> %s" % [from, RakanVersion.SCENE_SCHEMA_VERSION])
		return {"ok": true, "from": from, "to": doc.schema_version, "actions": actions}

	# Unknown major: do not guess. Report and refuse.
	return {
		"ok": false,
		"from": from,
		"to": RakanVersion.SCENE_SCHEMA_VERSION,
		"actions": actions,
		"reason": "إصدار مخطط %s غير معروف لهذا البناء." % from,
	}


func delete_scene(scene_id: String) -> bool:
	var path := "%s/%s.json" % [ROOT, _safe(scene_id)]
	if not FileAccess.file_exists(path):
		return false
	return DirAccess.remove_absolute(path) == OK


## Copies an external JSON file (e.g. picked by the user) into the project store.
func import_scenario(source_path: String) -> Dictionary:
	var result := SceneDocument.load_from_file(source_path)
	if result.has("error"):
		return {"ok": false, "error": String(result["error"]), "id": ""}
	var doc: SceneDocument = result["data"]
	var saved := save(doc)
	if not saved["ok"]:
		return {"ok": false, "error": String(saved["error"]), "id": ""}
	return {"ok": true, "error": "", "id": doc.scene_id, "path": String(saved["path"])}


## Writes a scene to `user://exports/` so it can be shared off the device.
func export_scenario(doc: SceneDocument) -> Dictionary:
	DirAccess.make_dir_recursive_absolute("user://exports")
	var path := "user://exports/%s.json" % _safe(doc.scene_id)
	var err := doc.save_to_file(path)
	return {"ok": err == OK, "path": path, "error": "" if err == OK else "فشل التصدير."}


func _peek(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	return json.data


func _safe(id: String) -> String:
	var out := ""
	for c in id:
		if c.is_valid_identifier() or c in "0123456789_-.":
			out += c
		else:
			out += "_"
	return out if out != "" else "scene"
