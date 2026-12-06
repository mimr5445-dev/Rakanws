## SceneInstance — one placed copy of a library asset inside a scene.
##
## The instance stores ONLY the asset id plus placement. Everything visual comes
## from the asset definition, so upgrading an asset upgrades every scene using it.
class_name SceneInstance
extends RefCounted

var id: String = ""
var asset_id: String = ""
var name: String = ""
## Vector3 position in world metres.
var position: Vector3 = Vector3.ZERO
## Yaw/pitch/roll in degrees (editor-friendly).
var rotation_deg: Vector3 = Vector3.ZERO
## Uniform-ish scale; Vector3 for flexibility.
var scale: Vector3 = Vector3.ONE
var properties: Dictionary = {}


static func from_dict(data: Dictionary) -> SceneInstance:
	var inst := SceneInstance.new()
	inst.id = String(data.get("id", ""))
	inst.asset_id = String(data.get("asset", ""))
	inst.name = String(data.get("name", inst.id))
	inst.position = _vec3(data.get("position", [0, 0, 0]))
	inst.rotation_deg = _vec3(data.get("rotation", [0, 0, 0]))
	var s = data.get("scale", [1, 1, 1])
	if s is float or s is int:
		inst.scale = Vector3.ONE * float(s)
	else:
		inst.scale = _vec3(s)
	if data.get("properties") is Dictionary:
		inst.properties = (data["properties"] as Dictionary).duplicate(true)
	return inst


static func _vec3(v) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO


func to_dict() -> Dictionary:
	return {
		"id": id,
		"asset": asset_id,
		"name": name,
		"position": [position.x, position.y, position.z],
		"rotation": [rotation_deg.x, rotation_deg.y, rotation_deg.z],
		"scale": [scale.x, scale.y, scale.z],
		"properties": properties,
	}
