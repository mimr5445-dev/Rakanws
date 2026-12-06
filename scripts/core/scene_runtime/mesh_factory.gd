## MeshFactory — the single place that turns an asset's `representation` block
## into a Godot node. Keeps AssetRegistry data-only and keeps the runtime free of
## per-asset special cases (Constitution Art. 1).
##
## Supported representation kinds (extend here, never in scene scripts):
##   {"kind": "box",    "size": [x,y,z], "color": "#rrggbb"}
##   {"kind": "capsule","radius": r, "height": h, "color": "#rrggbb"}
##   {"kind": "cylinder","radius": r, "height": h, "color": "#rrggbb"}
##   {"kind": "sphere", "radius": r, "color": "#rrggbb"}
##   {"kind": "mesh",   "path": "res://...glb"}   (reserved for real art later)
##   {"kind": "plane",  "size": [x,z], "color": "#rrggbb"}
class_name MeshFactory
extends RefCounted

const DEFAULT_COLOR := Color(0.75, 0.78, 0.82)


## Builds a Node3D subtree for the given asset definition.
## Returns a Node3D whose origin is the asset origin (attachment points are local to it).
static func build(asset: AssetDefinition) -> Node3D:
	var root := Node3D.new()
	root.name = safe_node_name(asset.id)

	var rep: Dictionary = asset.representation
	var kind := String(rep.get("kind", "box"))
	var body := _build_visual(kind, rep)
	if body != null:
		root.add_child(body)

	# Draw a small marker per attachment point so the studio can show them later.
	for pname in asset.attachment_points.keys():
		var v = asset.attachment_points[pname]
		if v is Vector3:
			var marker := Node3D.new()
			marker.name = "AP_%s" % pname
			marker.position = v
			root.add_child(marker)

	return root


static func _build_visual(kind: String, rep: Dictionary) -> Node3D:
	var color := _parse_color(rep.get("color", "#bfc6d0"))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = float(rep.get("roughness", 0.7))
	if bool(rep.get("metallic", false)):
		mat.metallic = 0.6

	var mesh := MeshInstance3D.new()
	mesh.name = "Body"

	match kind:
		"box":
			var size := _vec3(rep.get("size", [1, 1, 1]))
			var bm := BoxMesh.new()
			bm.size = size
			mesh.mesh = bm
		"capsule":
			var cm := CapsuleMesh.new()
			cm.radius = float(rep.get("radius", 0.4))
			cm.height = float(rep.get("height", 1.8))
			mesh.mesh = cm
		"cylinder":
			var cyl := CylinderMesh.new()
			cyl.top_radius = float(rep.get("radius", 0.4))
			cyl.bottom_radius = float(rep.get("radius", 0.4))
			cyl.height = float(rep.get("height", 1.0))
			mesh.mesh = cyl
		"sphere":
			var sm := SphereMesh.new()
			sm.radius = float(rep.get("radius", 0.5))
			sm.height = sm.radius * 2.0
			mesh.mesh = sm
		"plane":
			var size2 := _vec3(rep.get("size", [1, 1, 1]))
			var pm := PlaneMesh.new()
			pm.size = Vector2(size2.x, size2.z)
			mesh.mesh = pm
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		"mesh":
			var path := String(rep.get("path", ""))
			if path != "" and ResourceLoader.exists(path):
				var packed := load(path)
				if packed is PackedScene:
					var inst = (packed as PackedScene).instantiate()
					if inst is Node3D:
						inst.name = "Body"
						return inst
			return null
		_:
			var dbm := BoxMesh.new()
			dbm.size = Vector3.ONE
			mesh.mesh = dbm

	mesh.material_override = mat
	return mesh


## Adds a flat, lit ground plane. Used by the runtime when settings.environment.ground.
static func build_ground(size_m: float, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = "Ground"
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	mesh.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mesh.material_override = mat
	return mesh


static func _vec3(v) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ONE


static func _parse_color(value) -> Color:
	if value is Color:
		return value
	if value is String and (value as String).begins_with("#"):
		return Color.html(value)
	if value is Array and value.size() >= 3:
		return Color(float(value[0]), float(value[1]), float(value[2]))
	return DEFAULT_COLOR


static func safe_node_name(id: String) -> String:
	var out := id.replace(".", "_").replace("-", "_")
	return out if out != "" else "Instance"
