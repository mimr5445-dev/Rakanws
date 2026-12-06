## SceneRuntime — executes a validated SceneDocument inside a Godot 3D scene.
##
## Responsibilities (and ONLY these):
##   - own the Timeline and feed it the frame delta
##   - build/retire instance nodes via MeshFactory
##   - translate SceneEvents into calls on CameraDirector / AudioDirector /
##     EffectsDirector / internal motion & projectile maths
##   - expose play / pause / resume / stop / seek for the studio and exporter
##
## It contains NO per-asset logic and NO scene-specific branching.
## Event types are handled in `_dispatch`, which mirrors EventSchema.TYPES exactly.
class_name SceneRuntime
extends Node3D

signal scene_loaded(ok: bool, report: ValidationReport)
signal playhead_changed(ms: int)
signal state_changed(state_name: String)
signal event_handled(event_id: String)
signal instance_selected_descriptor(instance_id: String)

@export var auto_play: bool = false

var registry: AssetRegistry
var document: SceneDocument
var timeline: Timeline
var camera: Camera3D
var camera_director: CameraDirector
var audio_director: AudioDirector
var effects_director: EffectsDirector
var last_report: ValidationReport = ValidationReport.new()

## id -> { node: Node3D, asset: AssetDefinition, data: SceneInstance }
var _instances: Dictionary = {}
## active motions driven by the timeline clock
var _motions: Array[Dictionary] = []
var _projectiles: Array[Projectile] = []
## non-executable state flags: "instance_id/state" -> value
var _state_flags: Dictionary = {}
var _world_root: Node3D
var _fx_root: Node3D
var _env_root: Node3D

var _built: bool = false

## Stage tracing for hard-to-reproduce load failures.
## Enable with: RAKAN_DEBUG_STAGES=1 godot --headless ...
## Prints GitHub-annotation-shaped notices so CI can surface them through the API.
var debug_stages: bool = OS.has_environment("RAKAN_DEBUG_STAGES")


var _stage_seq: int = 0


func _stage(name: String) -> void:
	if debug_stages:
		# The sequence number is required: GitHub silently de-duplicates
		# annotations whose title AND message repeat.
		_stage_seq += 1
		print("::notice title=Stage%d::#%d %s" % [_stage_seq, _stage_seq, name])


func _ready() -> void:
	set_process(false)
	_build_skeleton()


func _build_skeleton() -> void:
	if _world_root != null:
		return
	_world_root = Node3D.new()
	_world_root.name = "World"
	add_child(_world_root)

	_env_root = Node3D.new()
	_env_root.name = "Environment"
	add_child(_env_root)

	_fx_root = Node3D.new()
	_fx_root.name = "Effects"
	add_child(_fx_root)

	camera = Camera3D.new()
	camera.name = "ProductionCamera"
	camera.fov = 55.0
	camera.position = Vector3(9.0, 6.0, 9.0)
	add_child(camera)
	camera.current = true

	camera_director = CameraDirector.new()
	camera_director.bind(camera)

	audio_director = AudioDirector.new()
	audio_director.setup(self, registry)

	effects_director = EffectsDirector.new()
	effects_director.setup(_fx_root, registry)

	timeline = Timeline.new()
	timeline.event_fired.connect(_on_event_fired)
	timeline.playhead_changed.connect(func(ms): playhead_changed.emit(ms))
	timeline.state_changed.connect(func(_s): state_changed.emit(timeline.state_name()))
	timeline.finished.connect(_on_finished)


func _on_finished() -> void:
	set_process(false)


# ------------------------------------------------------------------ loading

## Validates and loads a document. Returns the report; `ok` is report.is_valid().
func load_document(doc: SceneDocument, reg: AssetRegistry) -> ValidationReport:
	_stage("00:enter")
	registry = reg
	_build_skeleton()
	_stage("01:skeleton")
	audio_director.set_registry(reg)
	effects_director.set_registry(reg)

	_stage("02a:validator-new")
	var validator := SceneValidator.new()
	_stage("02b:validate-call")
	var report: ValidationReport = validator.validate(doc, reg)
	_stage("02c:report-is-null=%s" % str(report == null))
	_stage("03:validated errors=%d" % report.count_errors())
	last_report = report
	if not report.is_valid():
		_built = false
		document = null
		scene_loaded.emit(false, report)
		return report

	document = doc
	_stage("04:rebuild-world")
	_rebuild_world()
	_stage("05:world-built instances=%d" % _instances.size())

	_stage("06:timeline")
	timeline.configure(doc.duration_ms, doc.events_in_order())
	timeline.looping = bool(doc.settings.get("looping", false))
	_stage("07:timeline-configured")

	_stage("08:apply-settings")
	_apply_settings()
	_stage("09:preload-audio")
	audio_director.preload_assets(_collect_audio_assets())
	_stage("10:emit")
	_built = true
	scene_loaded.emit(true, report)
	_stage("11:loaded")

	if auto_play:
		play()
	return report


func _rebuild_world() -> void:
	for child in _world_root.get_children():
		child.queue_free()
	for child in _env_root.get_children():
		child.queue_free()
	_instances.clear()
	_motions.clear()
	_clear_projectiles()
	effects_director.clear()
	if document == null:
		return

	for inst in document.instances:
		_spawn_instance(inst)
	_build_environment()


func _build_environment() -> void:
	# Sun
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = true
	var lighting = document.settings.get("lighting", {})
	if not (lighting is Dictionary):
		lighting = {}
	var rot = lighting.get("sun_rotation_deg", [-40.0, -30.0, 0.0])
	if rot is Array and rot.size() == 3:
		sun.rotation_degrees = Vector3(float(rot[0]), float(rot[1]), float(rot[2]))
	sun.light_energy = 1.1
	_env_root.add_child(sun)

	var env = document.settings.get("environment", {})
	if not (env is Dictionary):
		env = {}
	if bool(env.get("ground", true)):
		var ground := MeshFactory.build_ground(60.0, Color(0.16, 0.18, 0.21))
		ground.position = Vector3.ZERO
		_env_root.add_child(ground)

	# A subtle environment so metal/roughness reads on mobile.
	var we := WorldEnvironment.new()
	var godot_env := Environment.new()
	godot_env.background_mode = Environment.BG_COLOR
	godot_env.background_color = Color(0.07, 0.08, 0.10)
	godot_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	godot_env.ambient_light_color = Color(0.55, 0.6, 0.7)
	godot_env.ambient_light_energy = float(env.get("ambient", 0.45))
	godot_env.fog_enabled = true
	godot_env.fog_light_color = Color(0.09, 0.10, 0.12)
	godot_env.fog_density = 0.008
	we.environment = godot_env
	_env_root.add_child(we)


func _spawn_instance(inst: SceneInstance) -> Node3D:
	var asset := registry.get_asset(inst.asset_id) if registry != null else null
	if asset == null:
		return null
	var node := MeshFactory.build(asset)
	node.name = MeshFactory.safe_node_name(inst.id)
	node.position = inst.position
	node.rotation_degrees = inst.rotation_deg
	node.scale = inst.scale
	_world_root.add_child(node)
	_instances[inst.id] = {"node": node, "asset": asset, "data": inst}
	return node


## Runtime spawn used by the `create_instance` event. Idempotent per id.
func spawn_dynamic(instance_id: String, asset_id: String, position: Vector3, rotation_deg: Vector3, scale: Vector3) -> Node3D:
	if _instances.has(instance_id):
		return _instances[instance_id]["node"]
	var asset := registry.get_asset(asset_id) if registry != null else null
	if asset == null:
		push_warning("[SceneRuntime] Cannot spawn unknown asset '%s'." % asset_id)
		return null
	var inst := SceneInstance.new()
	inst.id = instance_id
	inst.asset_id = asset_id
	inst.name = instance_id
	inst.position = position
	inst.rotation_deg = rotation_deg
	inst.scale = scale
	return _spawn_instance(inst)


# ----------------------------------------------------------------- settings

func _apply_settings() -> void:
	var cam = document.settings.get("camera", {})
	if not (cam is Dictionary):
		cam = {}
	var mode := String(cam.get("mode", "orbit"))
	var target_id := String(cam.get("target", ""))
	var target_node: Node3D = null
	if _instances.has(target_id):
		target_node = _instances[target_id]["node"]
	camera_director.set_base(mode, target_node, float(cam.get("fov", 55.0)))


# ---------------------------------------------------------------- transport

func play() -> void:
	if not _built:
		return
	_reset_live_state()
	timeline.play()
	set_process(true)
	state_changed.emit(timeline.state_name())


func pause() -> void:
	timeline.pause()
	state_changed.emit(timeline.state_name())


func resume() -> void:
	timeline.resume()
	set_process(true)
	state_changed.emit(timeline.state_name())


func stop() -> void:
	timeline.stop()
	_reset_live_state()
	set_process(false)
	state_changed.emit(timeline.state_name())


func seek(ms: int) -> void:
	timeline.seek(ms)
	# Active motions/projectiles cannot be reconstructed from a mid-scene seek;
	# snapping instances to their document positions is the honest behaviour.
	_reset_live_state()
	if timeline.is_playing():
		timeline.play()


func is_playing() -> bool:
	return timeline != null and timeline.is_playing()


func playhead_ms() -> int:
	return timeline.playhead_ms if timeline != null else 0


func _reset_live_state() -> void:
	_motions.clear()
	_clear_projectiles()
	_state_flags.clear()
	effects_director.clear()
	audio_director.stop_all()
	if document != null:
		for inst in document.instances:
			if _instances.has(inst.id):
				var node: Node3D = _instances[inst.id]["node"]
				node.position = inst.position
				node.rotation_degrees = inst.rotation_deg
				node.scale = inst.scale


# -------------------------------------------------------------------- frame

func _process(delta: float) -> void:
	step(delta * 1000.0)


## Advances the whole scene by an explicit time step (milliseconds).
##
## This is the ONE way time enters the runtime. `_process` calls it with the frame
## delta; the test suite calls it with fixed steps; the future video exporter will
## call it with `1000/fps`. Same code path everywhere = same result everywhere.
func step(delta_ms: float) -> void:
	if document == null or timeline == null:
		return
	timeline.process(delta_ms)
	_update_motions()
	var dt := delta_ms / 1000.0
	_update_projectiles(dt)
	camera_director.update(dt)
	effects_director.update(dt)


func _update_motions() -> void:
	if _motions.is_empty():
		return
	var now := timeline.playhead_ms
	var keep: Array[Dictionary] = []
	for m in _motions:
		if not _instances.has(m["id"]):
			continue
		var node: Node3D = _instances[m["id"]]["node"]
		var dur := maxf(float(m["duration_ms"]), 1.0)
		var t := clampf(float(now - int(m["start_ms"])) / dur, 0.0, 1.0)
		var e := _ease(t, String(m["easing"]))
		if m["kind"] == "move":
			node.position = (m["from_pos"] as Vector3).lerp(m["to_pos"] as Vector3, e)
			if bool(m.get("face", false)):
				var dir: Vector3 = (m["to_pos"] as Vector3) - (m["from_pos"] as Vector3)
				dir.y = 0.0
				if dir.length() > 0.01:
					node.rotation.y = atan2(dir.x, dir.z) + PI
		else:
			node.rotation_degrees = (m["from_rot"] as Vector3).lerp(m["to_rot"] as Vector3, e)
		if t < 1.0:
			keep.append(m)
	_motions = keep


func _update_projectiles(delta: float) -> void:
	if _projectiles.is_empty():
		return
	var speed_scale := timeline.speed if timeline.state == Timeline.State.PLAYING else 0.0
	if speed_scale <= 0.0:
		return
	var dt := delta * speed_scale
	var keep: Array[Projectile] = []
	for p in _projectiles:
		if p.impacted or not is_instance_valid(p.node):
			continue
		p.velocity.y += p.gravity * dt
		p.node.position += p.velocity * dt
		p.age_s += dt
		var pos := p.node.position
		var hit_ground := pos.y <= 0.05
		var expired := p.age_s >= p.life_s or pos.length() > 120.0
		if hit_ground or expired:
			p.impacted = true
			if p.on_impact.is_valid():
				p.on_impact.call(p.node.position)
			p.node.queue_free()
			continue
		keep.append(p)
	_projectiles = keep


func _clear_projectiles() -> void:
	for p in _projectiles:
		if is_instance_valid(p.node):
			p.node.queue_free()
	_projectiles.clear()


# ------------------------------------------------------------- event routing

func _on_event_fired(event: SceneEvent) -> void:
	if event == null:
		return
	_dispatch(event)
	event_handled.emit(event.id)


## Mirrors EventSchema.TYPES. Adding a case here requires adding the schema entry.
func _dispatch(event: SceneEvent) -> void:
	var p := event.params
	match event.type:
		"create_instance":
			spawn_dynamic(
				String(p.get("instance", "")),
				String(p.get("asset", "")),
				_vec3(p.get("position", [0, 0, 0])),
				_vec3(p.get("rotation", [0, 0, 0])),
				_vec3(p.get("scale", [1, 1, 1]))
			)

		"move_to":
			_start_motion(event, "move", {
				"to_pos": _vec3(p.get("position", [0, 0, 0])),
				"face": bool(p.get("face_direction", false)),
			})

		"rotate_to":
			_start_motion(event, "rotate", {"to_rot": _vec3(p.get("rotation_deg", [0, 0, 0]))})

		"play_animation":
			_play_animation(event)

		"shoot":
			_do_shoot(event)

		"spawn_effect":
			var pos := _vec3(p.get("position", [0, 0, 0]))
			if p.has("follow") and _instances.has(String(p["follow"])):
				pos = (_instances[String(p["follow"])]["node"] as Node3D).global_position
			effects_director.spawn(String(p.get("effect", "")), pos, {
				"duration_ms": int(p.get("duration_ms", 600)),
				"scale": float(p.get("scale", 1.0)),
			})

		"play_sound":
			var sp = null
			if p.has("position"):
				sp = _vec3(p["position"])
			audio_director.play(
				String(p.get("sound", "")),
				float(p.get("volume_db", 0.0)),
				float(p.get("pitch", 1.0)),
				sp
			)

		"camera_shot":
			_do_camera_shot(event)

		"set_state":
			_state_flags["%s/%s" % [event.target, String(p.get("state", ""))]] = p.get("value", true)

		"wait":
			pass

		"transition":
			# Screen transitions are owned by the studio UI layer; the runtime only
			# records that they happened so the exporter can bake them later.
			_state_flags["__transition__"] = p.get("transition", "")

		_:
			push_warning("[SceneRuntime] Unhandled event type '%s' (should have failed validation)." % event.type)


func _start_motion(event: SceneEvent, kind: String, extra: Dictionary) -> void:
	if not _instances.has(event.target):
		return
	var node: Node3D = _instances[event.target]["node"]
	var m := {
		"id": event.target,
		"kind": kind,
		"start_ms": timeline.playhead_ms,
		"duration_ms": int(event.params.get("duration_ms", 0)),
		"easing": String(event.params.get("easing", "smooth")),
	}
	if kind == "move":
		m["from_pos"] = node.position
		m["to_pos"] = extra["to_pos"]
		m["face"] = extra["face"]
	else:
		m["from_rot"] = node.rotation_degrees
		m["to_rot"] = extra["to_rot"]
	_motions.append(m)
	# instant completion for zero-duration events
	if int(m["duration_ms"]) <= 0:
		if kind == "move":
			node.position = extra["to_pos"]
		else:
			node.rotation_degrees = extra["to_rot"]
		_motions.pop_back()


func _play_animation(event: SceneEvent) -> void:
	if not _instances.has(event.target):
		return
	# Tweens only exist inside a SceneTree. Headless/detached runtimes (tests,
	# exporters) skip the decorative tween instead of erroring.
	if not is_inside_tree():
		return
	var asset: AssetDefinition = _instances[event.target]["asset"]
	var anim_name := String(event.params.get("animation", ""))
	if not asset.has_animation(anim_name):
		return
	var anim: Dictionary = asset.animations[anim_name]
	var node: Node3D = _instances[event.target]["node"]
	var loop := bool(event.params.get("loop", false))

	match String(anim.get("type", "")):
		"bob":
			var tw := create_tween()
			tw.set_loops(0 if loop else 1)
			tw.tween_property(node, "position:y", node.position.y + float(anim.get("amount", 0.12)), float(anim.get("duration_ms", 400)) / 1000.0)
			tw.tween_property(node, "position:y", node.position.y, float(anim.get("duration_ms", 400)) / 1000.0)
		"spin":
			var tw2 := create_tween()
			tw2.set_loops(0 if loop else 1)
			tw2.tween_property(node, "rotation_degrees:y", node.rotation_degrees.y + 360.0, float(anim.get("duration_ms", 1200)) / 1000.0)
		"recoil":
			var tw3 := create_tween()
			var back: Vector3 = node.position - node.transform.basis.z * float(anim.get("amount", 0.15))
			tw3.tween_property(node, "position", back, 0.08)
			tw3.tween_property(node, "position", node.position, 0.22)


func _do_shoot(event: SceneEvent) -> void:
	if not _instances.has(event.target):
		return
	var entry: Dictionary = _instances[event.target]
	var asset: AssetDefinition = entry["asset"]
	var node: Node3D = entry["node"]
	var p := event.params
	var point := String(p.get("attachment", ""))
	var muzzle_local := asset.attachment_world_offset(point)
	var muzzle_world: Vector3 = node.global_position + node.global_transform.basis * muzzle_local
	var dir: Vector3
	if p.has("target_instance") and _instances.has(String(p["target_instance"])):
		var target_node: Node3D = _instances[String(p["target_instance"])]["node"]
		dir = target_node.global_position - muzzle_world
	else:
		# Local-space direction rotated into world space (so "forward" follows the hull).
		dir = node.global_transform.basis * _vec3(p.get("direction", [0.0, 0.0, 1.0]))
	dir = dir.normalized()
	if dir.length() < 0.001:
		dir = Vector3.FORWARD

	if p.has("effect"):
		effects_director.spawn(String(p["effect"]), muzzle_world, {"duration_ms": 220, "scale": 0.8})
	if p.has("sound"):
		audio_director.play(String(p["sound"]), -4.0, 1.0, muzzle_world)

	var proj_asset_id := String(p.get("projectile_asset", ""))
	var proj_node: Node3D = null
	if proj_asset_id != "" and registry != null and registry.has(proj_asset_id):
		proj_node = MeshFactory.build(registry.get_asset(proj_asset_id))
	else:
		proj_node = _fallback_projectile()
	proj_node.position = muzzle_world
	if dir.length() > 0.01:
		proj_node.look_at(muzzle_world + dir, Vector3.UP)
	_world_root.add_child(proj_node)

	var proj := Projectile.new()
	proj.node = proj_node
	proj.velocity = dir * float(p.get("speed_mps", 40.0))
	proj.life_s = 4.0
	var impact_effect := String(p.get("impact_effect", ""))
	proj.on_impact = func(pos: Vector3):
		if impact_effect != "":
			effects_director.spawn(impact_effect, pos, {"duration_ms": 900, "scale": 1.2})
		if p.has("sound"):
			audio_director.play(String(p["sound"]), -12.0, 1.0, pos)
		camera_director.shake(0.12, 0.35)
	_projectiles.append(proj)


func _fallback_projectile() -> Node3D:
	var node := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	node.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.7, 0.2)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.1)
	m.emission_energy_multiplier = 2.0
	node.material_override = m
	return node


func _do_camera_shot(event: SceneEvent) -> void:
	if registry == null:
		return
	var p := event.params
	var shot_id := String(p.get("shot", ""))
	var shot_asset := registry.get_asset(shot_id)
	var target_node: Node3D = null
	if event.target != "" and _instances.has(event.target):
		target_node = _instances[event.target]["node"]
	elif p.has("target") and _instances.has(String(p["target"])):
		target_node = _instances[String(p["target"])]["node"]

	if shot_asset == null:
		# Shot as a plain instruction: position + look_at
		if p.has("position"):
			camera_director.set_base("fixed", null)
			camera.position = _vec3(p["position"])
			if p.has("look_at"):
				camera.look_at(_vec3(p["look_at"]), Vector3.UP)
		return

	var anims := shot_asset.animations
	var anim: Dictionary = {}
	if anims.has("run"):
		anim = anims["run"]
	elif anims.size() > 0:
		anim = anims.values()[0]
	if anim.is_empty():
		return
	var dur := int(p.get("duration_ms", 0))
	camera_director.play_shot(anim, dur, target_node)
	if anim.get("type") == "shake":
		return


# ------------------------------------------------------------------ helpers

func _collect_audio_assets() -> Array:
	var out: Array = []
	if document == null:
		return out
	for e in document.events:
		if e.type == "play_sound" and e.params.has("sound"):
			out.append(String(e.params["sound"]))
		if e.type == "shoot" and e.params.has("sound"):
			out.append(String(e.params["sound"]))
	return out


func instance_node(instance_id: String) -> Node3D:
	if _instances.has(instance_id):
		return _instances[instance_id]["node"]
	return null


func instance_ids() -> PackedStringArray:
	var ids := _instances.keys()
	ids.sort()
	return PackedStringArray(ids)


func instance_data(instance_id: String) -> SceneInstance:
	if _instances.has(instance_id):
		return _instances[instance_id]["data"]
	return null


## Studio edit: move an instance and write it back into the document (so save works).
func set_instance_position(instance_id: String, world_position: Vector3) -> bool:
	if not _instances.has(instance_id) or document == null:
		return false
	var node: Node3D = _instances[instance_id]["node"]
	node.position = world_position
	var data: SceneInstance = _instances[instance_id]["data"]
	data.position = world_position
	var doc_inst := document.get_instance(instance_id)
	if doc_inst != null:
		doc_inst.position = world_position
	return true


func state_flag(target: String, state: String, default_value = false):
	return _state_flags.get("%s/%s" % [target, state], default_value)


func live_projectile_count() -> int:
	return _projectiles.size()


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
	if v is Vector3:
		return v
	return Vector3.ZERO
