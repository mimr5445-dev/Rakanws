## AudioDirector — timed, pooled audio playback for one scene session.
##
## Contract:
##   setup(root: Node, registry: AssetRegistry)
##   play(asset_id, volume_db, pitch, spatial_position)   fire-and-forget
##   preload_assets(asset_ids)                            warm the cache
##   stop_all()
##   snapshot()/restore(dict)                             for seek/rewind
##
## Design notes (docs/AUDIO_SYSTEM.md):
##   - Buses: Master / SFX / Music / UI. Falls back to Master when a bus is absent.
##   - A fixed pool of AudioStreamPlayer(3D) avoids runtime allocation spikes on mobile.
##   - Sounds are streamed from `res://` paths declared by the asset (media field).
##     Missing audio files degrade to a warning, never a crash.
class_name AudioDirector
extends RefCounted

const POOL_SIZE := 12
const BUS_SFX := "SFX"
const BUS_MUSIC := "Music"

var _root: Node
var _registry: AssetRegistry
var _pool: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _next: int = 0
var _next_3d: int = 0
var _cache: Dictionary = {}  # path -> AudioStream
var _playing: Dictionary = {}  # asset_id -> count
var _warned: Dictionary = {}


func setup(root: Node, registry: AssetRegistry) -> void:
	_root = root
	_registry = registry
	if _root == null:
		return
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = _resolve_bus(BUS_SFX)
		_root.add_child(p)
		_pool.append(p)
	for i in 4:
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = _resolve_bus(BUS_SFX)
		p3.unit_size = 8.0
		_root.add_child(p3)
		_pool_3d.append(p3)


## Rebinds the registry (the runtime may be constructed before asset packs load).
func set_registry(value: AssetRegistry) -> void:
	_registry = value


func _resolve_bus(name: String) -> StringName:
	return StringName(name) if AudioServer.get_bus_index(name) != -1 else &"Master"


## Returns true when something was actually played.
func play(asset_id: String, volume_db: float = 0.0, pitch: float = 1.0, spatial_position = null) -> bool:
	if _registry == null:
		return false
	var asset := _registry.get_asset(asset_id)
	if asset == null:
		_warn_once("MISSING:%s" % asset_id, "Audio asset '%s' is not registered." % asset_id)
		return false
	var stream := _stream_for(asset)
	if stream == null:
		return false

	var is_music := asset.type == "music"
	if spatial_position is Vector3 and not _pool_3d.is_empty():
		var p3 := _pool_3d[_next_3d % _pool_3d.size()]
		_next_3d += 1
		p3.stream = stream
		p3.global_position = spatial_position
		p3.volume_db = volume_db
		p3.pitch_scale = clampf(pitch, 0.25, 4.0)
		p3.play()
	elif not _pool.is_empty():
		var p := _pool[_next % _pool.size()]
		_next += 1
		p.bus = _resolve_bus(BUS_MUSIC if is_music else BUS_SFX)
		p.stream = stream
		p.volume_db = volume_db
		p.pitch_scale = clampf(pitch, 0.25, 4.0)
		p.play()

	_playing[asset_id] = int(_playing.get(asset_id, 0)) + 1
	return true


func preload_assets(asset_ids: Array) -> void:
	if _registry == null:
		return
	for id in asset_ids:
		var asset := _registry.get_asset(String(id))
		if asset != null:
			_stream_for(asset)


func _stream_for(asset: AssetDefinition) -> AudioStream:
	var path := asset.media_path
	if path == "":
		_warn_once("NOMEDIA:%s" % asset.id, "Audio asset '%s' has no media path." % asset.id)
		return null
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		_warn_once("NOFILE:%s" % path, "Audio file not found: %s" % path)
		_cache[path] = null
		return null
	var res := load(path)
	if res is AudioStream:
		_cache[path] = res
		return res
	_warn_once("BADTYPE:%s" % path, "Resource at %s is not an AudioStream." % path)
	_cache[path] = null
	return null


func stop_all() -> void:
	for p in _pool:
		p.stop()
	for p in _pool_3d:
		p.stop()
	_playing.clear()


func snapshot() -> Dictionary:
	return _playing.duplicate()


func restore(_snap: Dictionary) -> void:
	# Audio cannot be truly resumed mid-stream; rewinding silences it, which is
	# the correct cinematic behaviour for a seek/rewind operation.
	stop_all()


func warnings() -> Array:
	return _warned.keys()


func _warn_once(key: String, message: String) -> void:
	if _warned.has(key):
		return
	_warned[key] = message
	push_warning("[AudioDirector] %s" % message)
