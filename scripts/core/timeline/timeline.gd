## Timeline — the single authoritative clock for one scene playback session.
##
## DESIGN RULE (Constitution Art. 1 / docs/TIMELINE_SYSTEM.md):
##   No other subsystem keeps its own time. Animation, camera, audio, and effects
##   all read `playhead_ms` from here, or are driven by events dispatched from here.
##   This is what makes seek / pause / resume / reset deterministic.
##
## Contract:
##   configure(duration_ms, events)   once, before play
##   play() / pause() / resume() / stop() / reset() / seek(ms) / set_speed(f)
##   process(delta, elapsed_ms)       called by the owner every frame with the
##                                    monotonic elapsed time (never Time.get_ticks_*
##                                    inside here — keeps it unit-testable)
##   signals: event_fired(event), playhead_changed(ms), state_changed(state),
##            finished()
##
## Determinism: an event with time `T` fires exactly once when the playhead first
## reaches `T` (inclusive), including when seeking forward. When seeking backwards,
## the "fired" set is rebuilt so a re-play of that range fires again.
class_name Timeline
extends RefCounted

signal event_fired(event: SceneEvent)
signal playhead_changed(playhead_ms: int)
signal state_changed(state: int)
signal finished()
signal looped()

enum State { STOPPED, PLAYING, PAUSED }

var duration_ms: int = 0
var playhead_ms: int = 0
var speed: float = 1.0
var looping: bool = false
var state: int = State.STOPPED

var _events: Array[SceneEvent] = []
var _fired: Dictionary = {}        # event id -> true
var _pending_deps: Dictionary = {} # event id -> true when blocked by deps
var _shadow: float = 0.0
var _finished_emitted: bool = false

## Optional gate: return true when the event may fire now. Used for dependency checks.
var depends_ready: Callable = Callable()


# ---------------------------------------------------------------- setup

func configure(scene_duration_ms: int, events: Array[SceneEvent]) -> void:
	duration_ms = max(0, scene_duration_ms)
	_events = []
	for e in events:
		_events.append(e)
	_events.sort_custom(func(a: SceneEvent, b: SceneEvent): return a.time_ms < b.time_ms)
	reset()


func event_count() -> int:
	return _events.size()


func events() -> Array[SceneEvent]:
	return _events


# ---------------------------------------------------------------- transport

func play() -> void:
	if state == State.PLAYING:
		return
	if state == State.STOPPED:
		playhead_ms = 0
		_fired.clear()
		_pending_deps.clear()
		_finished_emitted = false
		_shadow = 0.0
	_set_state(State.PLAYING)
	_dispatch_due()


func pause() -> void:
	if state != State.PLAYING:
		return
	_set_state(State.PAUSED)


func resume() -> void:
	if state != State.PAUSED:
		return
	_set_state(State.PLAYING)


func stop() -> void:
	playhead_ms = 0
	_shadow = 0.0
	_fired.clear()
	_pending_deps.clear()
	_finished_emitted = false
	_set_state(State.STOPPED)
	playhead_changed.emit(playhead_ms)


func reset() -> void:
	stop()


func set_speed(value: float) -> void:
	speed = clampf(value, 0.05, 8.0)


func is_playing() -> bool:
	return state == State.PLAYING


func progress() -> float:
	if duration_ms <= 0:
		return 0.0
	return clampf(float(playhead_ms) / float(duration_ms), 0.0, 1.0)


# ------------------------------------------------------------------ seek

func seek(target_ms: int) -> void:
	var clamped := clampi(target_ms, 0, duration_ms)
	var previous := playhead_ms
	playhead_ms = clamped
	_shadow = float(clamped)
	_finished_emitted = false

	if clamped < previous:
		# Rewind: rebuild fired set for the new range so scrubbing is repeatable.
		_rebuild_fired_state(clamped)
	else:
		_dispatch_due()

	playhead_changed.emit(playhead_ms)


func _rebuild_fired_state(up_to_ms: int) -> void:
	_fired.clear()
	_pending_deps.clear()
	for e in _events:
		if e.time_ms <= up_to_ms:
			_fired[e.id] = true


# ---------------------------------------------------------------- update

## Advance the clock. `delta_ms` is supplied by the caller (frame delta * 1000)
## so this class stays pure and unit-testable without a SceneTree.
func process(delta_ms: float) -> void:
	if state != State.PLAYING:
		return
	_shadow += delta_ms * speed
	var next := int(floor(_shadow))
	if next > duration_ms:
		next = duration_ms
	if next != playhead_ms:
		playhead_ms = next
		playhead_changed.emit(playhead_ms)
	_dispatch_due()

	if playhead_ms >= duration_ms:
		if looping and duration_ms > 0:
			_rebuild_fired_state(0)
			playhead_ms = 0
			_shadow = 0.0
			looped.emit()
			_dispatch_due()
		elif not _finished_emitted:
			_finished_emitted = true
			_set_state(State.STOPPED)
			finished.emit()


func _dispatch_due() -> void:
	var blocked_still: Dictionary = {}
	var fired_now: Array[SceneEvent] = []

	for e in _events:
		if _fired.has(e.id) and not _pending_deps.has(e.id):
			continue
		if e.time_ms > playhead_ms:
			continue
		if not _deps_satisfied(e):
			# keep pending only if it is still waiting on something unfired
			blocked_still[e.id] = true
			continue
		_fired[e.id] = true
		_pending_deps.erase(e.id)
		fired_now.append(e)

	_pending_deps = blocked_still

	for e in fired_now:
		event_fired.emit(e)

	# A dependency may have been released by an event fired in this same tick;
	# run one more pass so parallel chains resolve within the frame.
	if not fired_now.is_empty() and not _pending_deps.is_empty():
		_dispatch_next_pass()


func _dispatch_next_pass() -> void:
	var ready: Array[SceneEvent] = []
	for id in _pending_deps.keys():
		var e := _event_by_id(id)
		if e != null and _deps_satisfied(e):
			ready.append(e)
	for e in ready:
		_fired[e.id] = true
		_pending_deps.erase(e.id)
	for e in ready:
		event_fired.emit(e)


func _deps_satisfied(e: SceneEvent) -> bool:
	for dep in e.depends_on:
		if not _fired.has(dep):
			return false
	if depends_ready.is_valid() and depends_ready.call(e) == false:
		return false
	return true


func _event_by_id(id: String) -> SceneEvent:
	for e in _events:
		if e.id == id:
			return e
	return null


func _set_state(new_state: int) -> void:
	if state == new_state:
		return
	state = new_state
	state_changed.emit(state)


func state_name() -> String:
	match state:
		State.PLAYING:
			return "PLAYING"
		State.PAUSED:
			return "PAUSED"
		_:
			return "STOPPED"


## Test helper: number of events that have fired since the last reset/stop.
func fired_count() -> int:
	return _fired.size()


func has_fired(event_id: String) -> bool:
	return _fired.has(event_id)


func pending_count() -> int:
	return _pending_deps.size()
