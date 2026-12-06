## SceneDocument — the authoritative data model of a scene.
##
## This is plain data: no nodes, no timers, no side effects. The runtime
## (scripts/core/scene_runtime/) consumes it; the studio editor mutates it and
## saves it back. See docs/SCENE_FORMAT.md for the normative format.
class_name SceneDocument
extends RefCounted

var schema_version: String = RakanVersion.SCENE_SCHEMA_VERSION
var scene_id: String = ""
var title: String = ""
var duration_ms: int = 0
var engine_min_version: String = ""
## { "asset_id": { "version": "1.0.0", "required": true } }
var assets: Dictionary = {}
var instances: Array[SceneInstance] = []
var events: Array[SceneEvent] = []
## { "camera": {...}, "lighting": {...}, "environment": {...} }
var settings: Dictionary = {}
## Raw passthrough for blocks this build does not model yet (tracks/audio/transitions).
## Preserved on save so an older editor never destroys newer data.
var raw_extras: Dictionary = {}


const MODELED_KEYS := [
	"schema_version", "scene_id", "title", "duration_ms", "engine_min_version",
	"assets", "instances", "events", "settings",
]


static func create_empty(id: String = "untitled_scene") -> SceneDocument:
	var doc := SceneDocument.new()
	doc.scene_id = id
	doc.title = id
	doc.duration_ms = 10000
	doc.settings = {
		"camera": {"mode": "orbit", "target": "", "fov": 50.0},
		"lighting": {"sun_rotation_deg": [-40.0, -30.0, 0.0]},
		"environment": {"ambient": 0.25, "ground": true},
	}
	return doc


static func from_dict(data: Dictionary) -> SceneDocument:
	var doc := SceneDocument.new()
	doc.schema_version = String(data.get("schema_version", ""))
	doc.scene_id = String(data.get("scene_id", ""))
	doc.title = String(data.get("title", doc.scene_id))
	doc.duration_ms = int(data.get("duration_ms", 0))
	doc.engine_min_version = String(data.get("engine_min_version", ""))
	if data.get("assets") is Dictionary:
		doc.assets = (data["assets"] as Dictionary).duplicate(true)
	if data.get("instances") is Array:
		for raw in data["instances"]:
			if raw is Dictionary:
				doc.instances.append(SceneInstance.from_dict(raw))
	if data.get("events") is Array:
		for raw in data["events"]:
			if raw is Dictionary:
				doc.events.append(SceneEvent.from_dict(raw))
	if data.get("settings") is Dictionary:
		doc.settings = (data["settings"] as Dictionary).duplicate(true)
	for key in data.keys():
		if not MODELED_KEYS.has(key):
			doc.raw_extras[key] = data[key]
	return doc


func to_dict() -> Dictionary:
	var inst_array: Array = []
	for i in instances:
		inst_array.append(i.to_dict())
	var ev_array: Array = []
	for e in events:
		ev_array.append(e.to_dict())
	var out := raw_extras.duplicate(true)
	out["schema_version"] = schema_version
	out["scene_id"] = scene_id
	out["title"] = title
	out["duration_ms"] = duration_ms
	out["engine_min_version"] = engine_min_version
	out["assets"] = assets
	out["instances"] = inst_array
	out["events"] = ev_array
	out["settings"] = settings
	return out


func get_instance(id: String) -> SceneInstance:
	for i in instances:
		if i.id == id:
			return i
	return null


func get_event(id: String) -> SceneEvent:
	for e in events:
		if e.id == id:
			return e
	return null


## Registers an asset id (migrating from legacy usage). Keeps declared version data.
func declare_asset(asset_id: String, version: String = "1.0.0") -> void:
	if not assets.has(asset_id):
		assets[asset_id] = {"version": version, "required": true}


func add_instance(inst: SceneInstance) -> void:
	declare_asset(inst.asset_id)
	instances.append(inst)


## Events sorted by time, then by declaration order (stable).
func events_in_order() -> Array[SceneEvent]:
	var indexed: Array = []
	for i in events.size():
		indexed.append([events[i], i])
	indexed.sort_custom(func(a, b):
		if a[0].time_ms == b[0].time_ms:
			return a[1] < b[1]
		return a[0].time_ms < b[0].time_ms
	)
	var out: Array[SceneEvent] = []
	for pair in indexed:
		out.append(pair[0])
	return out


func save_to_file(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(to_dict(), "\t", false))
	f.close()
	return OK


## Returns { "data": SceneDocument } or { "error": String }.
static func load_from_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "File not found: %s" % path}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "Cannot open %s" % path}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {"error": "JSON parse error line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if not (json.data is Dictionary):
		return {"error": "Scene JSON root must be an object."}
	return {"data": SceneDocument.from_dict(json.data)}
