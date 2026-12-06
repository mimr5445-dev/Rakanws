## AssetDefinition — the in-memory contract of one library asset.
##
## Loaded from an Asset Pack manifest (content/asset_packs/<pack>/pack.json).
## A scene NEVER references a file path; it references `id`.
##
## Standard asset types:
##   character | vehicle | prop | environment | map
##   animation | effect | sound | music | camera_shot | transition
class_name AssetDefinition
extends RefCounted

const KNOWN_TYPES := [
	"character", "vehicle", "prop", "environment", "map",
	"animation", "effect", "sound", "music", "camera_shot", "transition",
]

## Stable identifier, e.g. "vehicle.test_tank_01".
var id: String = ""
var type: String = ""
var display_name: String = ""
var description: String = ""
var asset_version: String = "1.0.0"
var engine_min_version: String = ""
## Pack that owns this asset.
var pack_id: String = ""

## Visual representation: {"kind": "mesh_primitive", "primitive": "box", "size": [...]}
## The runtime knows a small set of built-in representation kinds; anything else
## must be added to MeshFactory, not hardcoded in scenes.
var representation: Dictionary = {}
## Named attachment points: { "muzzle": [x,y,z], "turret": [x,y,z] } — local space (metres).
var attachment_points: Dictionary = {}
## Capabilities exposed to the runtime, e.g. {"can_shoot": true, "movable": true}.
var capabilities: Dictionary = {}
## Scripted animations available: { "drive_forward": { "duration_ms": 1000, ... } }
var animations: Dictionary = {}
## Free-form properties consumed by directors (mass, max_speed_mps, ...).
var properties: Dictionary = {}
## Asset ids this asset depends on.
var dependencies: Array[String] = []
var preview_image: String = ""
var license: String = ""
var source: String = ""
## Optional media path for sound/music assets and textures.
var media_path: String = ""


static func from_dict(data: Dictionary, owning_pack: String) -> AssetDefinition:
	var a := AssetDefinition.new()
	a.id = String(data.get("id", "")).strip_edges()
	a.type = String(data.get("type", "")).strip_edges()
	a.display_name = String(data.get("display_name", a.id))
	a.description = String(data.get("description", ""))
	a.asset_version = String(data.get("version", "1.0.0"))
	a.engine_min_version = String(data.get("engine_min_version", ""))
	a.pack_id = owning_pack
	if data.get("representation") is Dictionary:
		a.representation = (data["representation"] as Dictionary).duplicate(true)
	if data.get("attachment_points") is Dictionary:
		for key in data["attachment_points"]:
			var v = data["attachment_points"][key]
			if v is Array and v.size() == 3:
				a.attachment_points[String(key)] = Vector3(float(v[0]), float(v[1]), float(v[2]))
			elif v is Dictionary:
				a.attachment_points[String(key)] = v.duplicate(true)
	if data.get("capabilities") is Dictionary:
		a.capabilities = (data["capabilities"] as Dictionary).duplicate(true)
	if data.get("animations") is Dictionary:
		a.animations = (data["animations"] as Dictionary).duplicate(true)
	if data.get("properties") is Dictionary:
		a.properties = (data["properties"] as Dictionary).duplicate(true)
	if data.get("dependencies") is Array:
		for d in data["dependencies"]:
			a.dependencies.append(String(d))
	a.preview_image = String(data.get("preview", ""))
	a.license = String(data.get("license", ""))
	a.source = String(data.get("source", ""))
	a.media_path = String(data.get("media", ""))
	return a


func has_attachment(point: String) -> bool:
	return attachment_points.has(point)


func attachment_world_offset(point: String) -> Vector3:
	if not attachment_points.has(point):
		return Vector3.ZERO
	var v = attachment_points[point]
	if v is Vector3:
		return v
	return Vector3.ZERO


func has_animation(name: String) -> bool:
	return animations.has(name)


func supports(capability: String) -> bool:
	return bool(capabilities.get(capability, false))


func to_dict() -> Dictionary:
	return {
		"id": id,
		"type": type,
		"display_name": display_name,
		"description": description,
		"version": asset_version,
		"engine_min_version": engine_min_version,
		"pack_id": pack_id,
		"representation": representation,
		"attachment_points": attachment_points,
		"capabilities": capabilities,
		"animations": animations,
		"properties": properties,
		"dependencies": dependencies,
		"preview": preview_image,
		"license": license,
		"source": source,
		"media": media_path,
	}
