extends TestCase

var fired: Array[String] = []


func _make(events: Array[Dictionary], duration: int = 5000) -> Timeline:
	fired.clear()
	var evs: Array[SceneEvent] = []
	for d in events:
		evs.append(SceneEvent.from_dict(d))
	var tl := Timeline.new()
	tl.configure(duration, evs)
	tl.event_fired.connect(func(e: SceneEvent): fired.append(e.id))
	return tl


func test_starts_stopped_at_zero() -> void:
	var tl := _make([])
	assert_eq(tl.state, Timeline.State.STOPPED, "initial state")
	assert_eq(tl.playhead_ms, 0, "initial playhead")


func test_events_fire_in_time_order() -> void:
	var tl := _make([
		{"id": "c", "type": "wait", "time_ms": 900},
		{"id": "a", "type": "wait", "time_ms": 100},
		{"id": "b", "type": "wait", "time_ms": 500},
	])
	tl.play()
	for i in 20:
		tl.process(50.0)
	assert_eq(fired, ["a", "b", "c"], "events fire in ascending time")


func test_event_fires_exactly_once() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}])
	tl.play()
	for i in 40:
		tl.process(16.0)
	assert_eq(fired.size(), 1, "no duplicate firing")


func test_pause_freezes_playhead_and_events() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 500}])
	tl.play()
	tl.process(100.0)
	tl.pause()
	var frozen := tl.playhead_ms
	for i in 30:
		tl.process(16.0)
	assert_eq(tl.playhead_ms, frozen, "playhead must not advance while paused")
	assert_eq(fired.size(), 0, "no event fires while paused")


func test_resume_continues_from_paused_position() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 500}])
	tl.play()
	tl.process(200.0)
	tl.pause()
	tl.resume()
	tl.process(400.0)
	assert_eq(fired, ["a"], "event fires after resume passes its time")
	assert_true(tl.playhead_ms >= 500, "playhead continues from pause point")


func test_stop_resets_and_allows_replay() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}])
	tl.play()
	tl.process(300.0)
	tl.stop()
	assert_eq(tl.playhead_ms, 0, "stop rewinds")
	assert_eq(tl.state, Timeline.State.STOPPED, "stop state")
	tl.play()
	tl.process(300.0)
	assert_eq(fired, ["a", "a"], "replay fires the event again")


func test_reset_during_playback_replays() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}])
	tl.play()
	tl.process(300.0)
	tl.reset()
	tl.play()
	tl.process(300.0)
	assert_eq(fired.size(), 2, "reset makes the timeline replayable")


func test_seek_forward_fires_passed_events() -> void:
	var tl := _make([
		{"id": "a", "type": "wait", "time_ms": 100},
		{"id": "b", "type": "wait", "time_ms": 400},
	])
	tl.play()
	tl.seek(500)
	assert_eq(fired, ["a", "b"], "seeking forward fires crossed events")


func test_seek_backward_rearms_events() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}])
	tl.play()
	tl.process(300.0)
	assert_eq(fired.size(), 1, "fired once")
	tl.seek(0)
	assert_eq(tl.playhead_ms, 0, "rewound")
	tl.process(300.0)
	assert_eq(fired.size(), 2, "event can fire again after rewinding")


func test_seek_clamps_to_bounds() -> void:
	var tl := _make([], 1000)
	tl.seek(-50)
	assert_eq(tl.playhead_ms, 0, "lower clamp")
	tl.seek(99999)
	assert_eq(tl.playhead_ms, 1000, "upper clamp")


func test_playback_speed_affects_playhead() -> void:
	var tl := _make([], 10000)
	tl.play()
	tl.set_speed(2.0)
	for i in 10:
		tl.process(50.0)  # 500 ms real -> 1000 ms scene
	assert_almost(float(tl.playhead_ms), 1000.0, 2.0, "2x speed doubles playhead")


func test_speed_is_clamped() -> void:
	var tl := _make([], 1000)
	tl.set_speed(0.0001)
	assert_true(tl.speed >= 0.05, "speed floor")
	tl.set_speed(999.0)
	assert_true(tl.speed <= 8.0, "speed ceiling")


func test_dependency_blocks_until_parent_fires() -> void:
	var tl := _make([
		{"id": "parent", "type": "wait", "time_ms": 100},
		{"id": "child", "type": "wait", "time_ms": 150, "depends_on": ["parent"]},
	])
	tl.play()
	tl.process(120.0)
	assert_eq(fired, ["parent"], "child waits for parent")
	tl.process(100.0)
	assert_eq(fired, ["parent", "child"], "child fires after parent")


func test_dependency_chain_resolves_in_same_tick() -> void:
	var tl := _make([
		{"id": "a", "type": "wait", "time_ms": 100},
		{"id": "b", "type": "wait", "time_ms": 100, "depends_on": ["a"]},
		{"id": "c", "type": "wait", "time_ms": 100, "depends_on": ["b"]},
	])
	tl.play()
	tl.process(100.0)
	assert_eq(fired, ["a", "b", "c"], "chains resolve without extra frames")


func test_child_of_later_parent_waits_for_actual_parent() -> void:
	var tl := _make([
		{"id": "slow", "type": "wait", "time_ms": 400},
		{"id": "fast_child", "type": "wait", "time_ms": 100, "depends_on": ["slow"]},
	])
	tl.play()
	tl.process(150.0)
	assert_eq(fired.size(), 0, "child must not jump ahead of its parent")
	tl.process(300.0)
	assert_eq(fired, ["slow", "fast_child"], "both fire once parent is reached")


func test_parallel_events_fire_together() -> void:
	var tl := _make([
		{"id": "p1", "type": "wait", "time_ms": 300},
		{"id": "p2", "type": "wait", "time_ms": 300},
		{"id": "p3", "type": "wait", "time_ms": 300},
	])
	tl.play()
	tl.process(300.0)
	assert_eq(fired.size(), 3, "simultaneous events all fire")


func test_finished_signal_and_state() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}], 500)
	var done := [false]
	tl.finished.connect(func(): done[0] = true)
	tl.play()
	for i in 40:
		tl.process(20.0)
	assert_true(done[0], "finished emitted")
	assert_eq(tl.state, Timeline.State.STOPPED, "state returns to STOPPED")
	assert_eq(tl.playhead_ms, 500, "playhead ends at duration")


func test_looping_restarts_playhead() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}], 400)
	tl.looping = true
	var loops := [0]
	tl.looped.connect(func(): loops[0] += 1)
	tl.play()
	for i in 60:
		tl.process(20.0)
	assert_true(loops[0] >= 1, "looped at least once")
	assert_true(tl.state == Timeline.State.PLAYING, "keeps playing while looping")


func test_timeline_does_not_advance_when_stopped() -> void:
	var tl := _make([{"id": "a", "type": "wait", "time_ms": 100}])
	tl.process(1000.0)
	assert_eq(tl.playhead_ms, 0, "no auto-start")
	assert_eq(fired.size(), 0, "no events while stopped")
