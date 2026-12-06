## EffectsDirector — spawns and retires visual effects by registered asset id.
##
## Contract:
##   setup(root: Node, registry: AssetRegistry)
##   spawn(asset_id, position: Vector3, opts: Dictionary) -> Node3D (null on failure)
##   update(delta)                        advances lifetimes with the scene clock
##   clear()                              removes all live effects (stop/seek)
##   live_count()
##
## Effects are DATA: an "effect" asset declares its look via `properties.preset`
## (one of the built-in presets in _build_preset). Adding a new preset is a change
## to this file + an ADR-style note; adding a new *effect* is an asset-only change.
class_name EffectsDirector
extends RefCounted

const PRESET_FLASH := "flash"
const PRESET_EXPLOSION := "explosion"
const PRESET_MUZZLE := "muzzle"
const PRESET_SMOKE := "smoke"

var _root: Node
var _registry: AssetRegistry
var _live: Array[Dictionary] = []  # { node, ttl, life, spin }


func setup(root: Node, registry: AssetRegistry) -> void:
	_root = root
	_registry = registry


## Rebinds the registry (the runtime may be constructed before asset packs load).
func set_registry(value: AssetRegistry) -> void:
	_registry = value


func spawn(asset_id: String, position: Vector3, opts: Dictionary = {}) -> Node3D:
	if _root == null or _registry == null:
		return null
	var asset := _registry.get_asset(asset_id)
	if asset == null:
		push_warning("[EffectsDirector] Effect asset '%s' is not registered." % asset_id)
		return null

	var preset := String(asset.properties.get("preset", PRESET_FLASH))
	var node := _build_preset(asset, preset)
	if node == null:
		return null

	node.global_position = position
	var scale_factor := float(opts.get("scale", 1.0))
	node.scale = Vector3.ONE * scale_factor
	_root.add_child(node)

	var ttl_ms := int(opts.get("duration_ms", asset.properties.get("duration_ms", 600)))
	var spin := Vector3(0.0, 180.0, 0.0) if preset == PRESET_SMOKE else Vector3.ZERO
	_live.append({"node": node, "ttl": float(ttl_ms) / 1000.0, "life": 0.0, "spin": spin})
	return node


func _build_preset(asset: AssetDefinition, preset: String) -> Node3D:
	var color := _color_of(asset)
	var root := Node3D.new()
	root.name = MeshFactory.safe_node_name(asset.id)
	if asset.id == "":
		return null

	match preset:
		PRESET_MUZZLE:
			var sphere := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.22
			sm.height = 0.44
			sphere.mesh = sm
			sphere.material_override = _unshaded(color, 2.0)
			root.add_child(sphere)
			var light := OmniLight3D.new()
			light.light_color = color
			light.light_energy = 3.0
			light.omni_range = 4.0
			root.add_child(light)
		PRESET_EXPLOSION:
			for i in 10:
				var piece := MeshInstance3D.new()
				var bm := BoxMesh.new()
				var s := randf_range(0.12, 0.35)
				bm.size = Vector3(s, s, s)
				piece.mesh = bm
				piece.material_override = _unshaded(color, 1.6)
				var dir := Vector3(randf_range(-1, 1), randf_range(0.1, 1), randf_range(-1, 1)).normalized()
				piece.position = dir * 0.35
				root.add_child(piece)
			var flash := MeshInstance3D.new()
			var fm := SphereMesh.new()
			fm.radius = 0.5
			fm.height = 1.0
			flash.mesh = fm
			flash.material_override = _unshaded(Color(1.0, 0.85, 0.5), 2.5)
			root.add_child(flash)
			var olight := OmniLight3D.new()
			olight.light_color = color
			olight.light_energy = 6.0
			olight.omni_range = 12.0
			root.add_child(olight)
		PRESET_SMOKE:
			for i in 6:
				var puff := MeshInstance3D.new()
				var psm := SphereMesh.new()
				var r := randf_range(0.3, 0.7)
				psm.radius = r
				psm.height = r * 2.0
				puff.mesh = psm
				puff.material_override = _transparent(color)
				puff.position = Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.8), randf_range(-0.4, 0.4))
				root.add_child(puff)
		_: # flash
			var flash2 := MeshInstance3D.new()
			var fsm := SphereMesh.new()
			fsm.radius = 0.4
			fsm.height = 0.8
			flash2.mesh = fsm
			flash2.material_override = _unshaded(color, 3.0)
			root.add_child(flash2)
			var light2 := OmniLight3D.new()
			light2.light_color = color
			light2.light_energy = 4.0
			light2.omni_range = 8.0
			root.add_child(light2)
	return root


func update(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for entry in _live:
		var node = entry["node"]
		if not is_instance_valid(node):
			continue
		entry["life"] = float(entry["life"]) + delta
		var t: float = float(entry["life"])
		var ttl: float = float(entry["ttl"])
		var spin: Vector3 = entry["spin"]
		if spin != Vector3.ZERO and node is Node3D:
			(node as Node3D).rotate_y(deg_to_rad(spin.y) * delta)
		if t >= ttl:
			node.queue_free()
			continue
		# fade + grow towards end of life
		var p := clampf(t / maxf(ttl, 0.001), 0.0, 1.0)
		if node is Node3D:
			var s := 1.0 + p * 0.6
			(node as Node3D).scale = (node as Node3D).scale.lerp(Vector3.ONE * s, 0.3)
		keep.append(entry)
	_live = keep


func clear() -> void:
	for entry in _live:
		var node = entry["node"]
		if is_instance_valid(node):
			node.queue_free()
	_live.clear()


func live_count() -> int:
	return _live.size()


func _color_of(asset: AssetDefinition) -> Color:
	var c = asset.properties.get("color", "#ffcc66")
	if c is String and (c as String).begins_with("#"):
		return Color.html(c)
	if c is Array and c.size() >= 3:
		return Color(float(c[0]), float(c[1]), float(c[2]))
	return Color(1.0, 0.8, 0.4)


func _unshaded(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(color.r * energy, color.g * energy, color.b * energy, 1.0)
	m.disable_receive_shadows = true
	return m


func _transparent(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(color.r, color.g, color.b, 0.35)
	m.roughness = 1.0
	return m
