## CameraDirector — owns the production camera and the registered camera shots.
##
## Contract:
##   bind(camera: Camera3D)
##   set_base(mode, target_node, fov)             from scene settings
##   play_shot(shot: AssetDefinition, params)     registered camera_shot assets
##   follow(target: Node3D, delta)                per-frame follow behaviour
##   update(delta)                                per-frame maintenance
##
## Shots are DATA (asset type "camera_shot"), e.g.
##   {"id":"camera.orbit_slow","type":"camera_shot","animations":{"run":{"mode":"orbit",...}}}
## Adding a shot style = adding an asset, not editing this file.
class_name CameraDirector
extends RefCounted

var camera: Camera3D
var mode: String = "orbit"
var target: Node3D
var fov: float = 55.0

var _shot_active: bool = false
var _shot_elapsed: float = 0.0
var _shot_duration_ms: int = 0
var _shot_from: Vector3 = Vector3.ZERO
var _shot_to: Vector3 = Vector3.ZERO
var _shot_look_from: Vector3 = Vector3.ZERO
var _shot_look_to: Vector3 = Vector3.ZERO
var _shot_easing: String = "smooth"

var _orbit_angle: float = 0.0
var _follow_offset: Vector3 = Vector3(0.0, 3.2, 6.5)
var _shake_amount: float = 0.0
var _shake_decay: float = 0.0


func bind(cam: Camera3D) -> void:
	camera = cam
	if camera != null:
		camera.fov = fov


func set_base(p_mode: String, p_target: Node3D, p_fov: float = 55.0) -> void:
	mode = p_mode if ["orbit", "follow", "fixed", "free"].has(p_mode) else "orbit"
	target = p_target
	fov = p_fov
	if camera != null:
		camera.fov = fov
	if mode == "fixed" and camera != null:
		camera.position = Vector3(8.0, 6.0, 8.0)
		camera.look_at(Vector3.ZERO, Vector3.UP)


## Starts a registered camera shot. `anim` is the shot's animation dictionary.
func play_shot(anim: Dictionary, duration_ms_override: int = 0, target_node: Node3D = null) -> void:
	if anim.is_empty():
		return
	mode = String(anim.get("mode", "orbit"))
	if target_node != null:
		target = target_node
	_shot_easing = String(anim.get("easing", "smooth"))
	var dur := duration_ms_override if duration_ms_override > 0 else int(anim.get("duration_ms", 1200))
	_shot_duration_ms = maxi(dur, 1)
	_shot_elapsed = 0.0
	_shot_active = true

	_shot_from = camera.position if camera != null else Vector3.ZERO
	_shot_look_from = _current_look_point()

	var offset := _vec3(anim.get("offset", [0.0, 0.0, 0.0]))
	var anchor := _target_position()
	_shot_to = anchor + offset
	var look: Variant = anim.get("look_at", null)
	if look is Array:
		_shot_look_to = _vec3(look)
	else:
		_shot_look_to = anchor

	if String(anim.get("type", "")) == "shake" and camera != null:
		shake(float(anim.get("amount", 0.08)), float(anim.get("decay_ms", 400)) / 1000.0)

	if anim.has("fov") and camera != null:
		camera.fov = float(anim["fov"])


func shake(amount: float, decay_seconds: float) -> void:
	_shake_amount = maxf(_shake_amount, amount)
	_shake_decay = maxf(decay_seconds, 0.05)


func update(delta: float) -> void:
	if camera == null:
		return

	if _shot_active:
		_shot_elapsed += delta * 1000.0
		var t := clampf(_shot_elapsed / float(_shot_duration_ms), 0.0, 1.0)
		var e := _ease(t, _shot_easing)
		camera.position = _shot_from.lerp(_shot_to, e)
		var look := _shot_look_from.lerp(_shot_look_to, e)
		_apply_shake()
		if camera.position.distance_to(look) > 0.01:
			camera.look_at(look, Vector3.UP)
		if t >= 1.0:
			_shot_active = false
		return

	match mode:
		"orbit":
			_orbit_angle += delta * 0.18
			var anchor := _target_position()
			var radius := 9.0
			var height := 5.0
			camera.position = anchor + Vector3(cos(_orbit_angle) * radius, height, sin(_orbit_angle) * radius)
			_apply_shake()
			camera.look_at(anchor, Vector3.UP)
		"follow":
			var anchor := _target_position()
			var wanted := anchor + _follow_offset
			camera.position = camera.position.lerp(wanted, clampf(delta * 3.2, 0.0, 1.0))
			_apply_shake()
			camera.look_at(anchor + Vector3(0.0, 0.8, 0.0), Vector3.UP)
		"fixed", "free":
			_apply_shake()


func is_shot_active() -> bool:
	return _shot_active


func _apply_shake() -> void:
	if _shake_amount <= 0.0001 or camera == null:
		_shake_amount = 0.0
		return
	var rng := Vector3(
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0),
		randf_range(-1.0, 1.0)
	) * _shake_amount
	camera.position += rng
	_shake_amount = maxf(0.0, _shake_amount - _shake_decay * _shake_amount)
	if _shake_amount < 0.001:
		_shake_amount = 0.0


func _target_position() -> Vector3:
	if target != null and is_instance_valid(target):
		return target.global_position
	return Vector3.ZERO


func _current_look_point() -> Vector3:
	if camera == null:
		return Vector3.ZERO
	return camera.global_position + (-camera.global_transform.basis.z) * 10.0


func _ease(t: float, kind: String) -> float:
	match kind:
		"linear":
			return t
		"in":
			return t * t
		"out":
			return 1.0 - (1.0 - t) * (1.0 - t)
		_:
			return t * t * (3.0 - 2.0 * t)


func _vec3(v) -> Vector3:
	if v is Array and v.size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return Vector3.ZERO
