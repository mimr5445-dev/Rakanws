## EventSchema — the closed, versioned table of event types the runtime executes.
##
## THIS FILE IS A SHARED CONTRACT. Changing a param name or type is a breaking
## change: bump SCENE_SCHEMA_VERSION and update schemas/scenarios/scene.schema.json.
##
## To add a new event type:
##   1. add an entry here (type -> required/optional params)
##   2. add a handler registered in EventHandlers._register_defaults()
##   3. update docs/SCENE_FORMAT.md + the JSON schema
##   4. add a unit test in tests/unit/test_event_schema.gd
##
## An event type that is not in this table must fail validation. Never execute it.
class_name EventSchema
extends RefCounted

## type -> {
##   "required": { param: TYPE_NAME },
##   "optional": { param: TYPE_NAME },
##   "target": "instance" | "none" | "asset" | "camera",
##   "doc": String
## }
## TYPE_NAME is one of: "float", "int", "bool", "string", "vec3", "color", "array", "dict"
const TYPES := {
	"create_instance": {
		"required": {"asset": "string", "instance": "string"},
		"optional": {"position": "vec3", "rotation": "vec3", "scale": "vec3", "name": "string"},
		"target": "none",
		"doc": "Instantiates a library asset into the live scene at runtime.",
	},
	"move_to": {
		"required": {"position": "vec3", "duration_ms": "int"},
		"optional": {"easing": "string", "face_direction": "bool"},
		"target": "instance",
		"doc": "Tweens the instance to a world position over duration.",
	},
	"rotate_to": {
		"required": {"rotation_deg": "vec3", "duration_ms": "int"},
		"optional": {"easing": "string"},
		"target": "instance",
		"doc": "Tweens the instance yaw/pitch/roll in degrees.",
	},
	"play_animation": {
		"required": {"animation": "string"},
		"optional": {"loop": "bool", "speed": "float"},
		"target": "instance",
		"doc": "Plays a scripted animation declared by the asset.",
	},
	"shoot": {
		"required": {"attachment": "string", "speed_mps": "float"},
		"optional": {"projectile_asset": "string", "direction": "vec3", "target_instance": "string",
					 "effect": "string", "sound": "string", "impact_effect": "string"},
		"target": "instance",
		"doc": "Spawns a projectile from an attachment point; optional muzzle effect/sound.",
	},
	"spawn_effect": {
		"required": {"effect": "string", "position": "vec3"},
		"optional": {"duration_ms": "int", "scale": "float", "follow": "string"},
		"target": "none",
		"doc": "Plays a registered effect at a world position.",
	},
	"play_sound": {
		"required": {"sound": "string"},
		"optional": {"volume_db": "float", "pitch": "float", "position": "vec3"},
		"target": "none",
		"doc": "Plays a registered sound/music asset.",
	},
	"camera_shot": {
		"required": {"shot": "string"},
		"optional": {"target": "string", "duration_ms": "int", "position": "vec3", "look_at": "vec3"},
		"target": "asset",
		"doc": "Switches/animates the active camera using a registered camera shot.",
	},
	"set_state": {
		"required": {"state": "string"},
		"optional": {"value": "string", "delay_ms": "int"},
		"target": "instance",
		"doc": "Sets a named, non-executable state flag on an instance (e.g. engine_on).",
	},
	"wait": {
		"required": {},
		"optional": {"duration_ms": "int"},
		"target": "none",
		"doc": "Barrier marker: nothing depends on it implicitly; useful for track layout.",
	},
	"transition": {
		"required": {"transition": "string"},
		"optional": {"duration_ms": "int", "color": "color"},
		"target": "none",
		"doc": "Screen transition (fade etc.) using a registered transition asset.",
	},
}

## Tracks are a UI grouping concept; any string is allowed but these are canonical.
const CANONICAL_TRACKS := ["camera", "motion", "action", "audio", "effects", "ui"]


static func is_known(type: String) -> bool:
	return TYPES.has(type)


static func known_types() -> PackedStringArray:
	var keys := TYPES.keys()
	keys.sort()
	return PackedStringArray(keys)


static func spec(type: String) -> Dictionary:
	return TYPES.get(type, {})


static func required_params(type: String) -> Dictionary:
	return spec(type).get("required", {})


static func optional_params(type: String) -> Dictionary:
	return spec(type).get("optional", {})


static func target_kind(type: String) -> String:
	return String(spec(type).get("target", "none"))


## Verifies one param value against the declared type name.
static func value_matches(type_name: String, value) -> bool:
	match type_name:
		"float":
			return value is float or value is int
		"int":
			return value is int or (value is float and abs(float(value) - roundf(float(value))) < 0.0001)
		"bool":
			return value is bool
		"string":
			return value is String
		"vec3":
			return value is Array and value.size() == 3 and _is_num_array(value)
		"color":
			return (value is Array and value.size() in [3, 4] and _is_num_array(value)) or value is String
		"array":
			return value is Array
		"dict":
			return value is Dictionary
		_:
			return false


static func _is_num_array(a: Array) -> bool:
	for v in a:
		if not (v is float or v is int):
			return false
	return true
