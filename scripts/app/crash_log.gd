## CrashLog — the last-resort recorder for events that kill the app.
##
## Why this exists: the owner tests on a phone with no PC and no logcat. When the
## app dies there is no terminal to read and no stack trace to paste. This autoload
## keeps a session log in `user://logs/` plus a heartbeat, and on the next launch it
## reports whether the previous session ended cleanly.
##
## What it CAN prove:
##   - the app started, and how long until the first frame
##   - it went to background / came back / was closed by the user
##   - the previous run did NOT close cleanly  -> crash, OOM kill, or swipe-kill
##   - marker lines written by app code before a failure
##
## What it CANNOT prove (stated here on purpose):
##   - a native crash inside the engine before any script runs
##   - a stack trace (GDScript has no way to install a global handler)
## So it narrows the window and gives a shareable artifact; it is not a debugger.
##
## Contract:
##   record(kind, message) -> append one line
##   heartbeat(note)       -> periodic liveness line
##   build_report()        -> String, one shareable text block
##   save_report()         -> String path under user://exports/
extends Node
class_name CrashLogRecorder

const LOG_DIR := "user://logs"
const CURRENT_LOG := "user://logs/session.log"
const PREVIOUS_LOG := "user://logs/previous_session.log"
const EXPORT_DIR := "user://exports"
const MAX_BYTES := 512 * 1024
const CLEAN_EXIT_MARKER := "[exit_clean]"

var session_id: String = ""
var started_unix: int = 0

var _first_frame_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(LOG_DIR)
	started_unix = int(Time.get_unix_time_from_system())

	var previous := _read(PREVIOUS_LOG)
	var ended_cleanly := previous.contains(CLEAN_EXIT_MARKER)

	_rotate()

	session_id = "%s-p%d" % [
		Time.get_datetime_string_from_system(true).replace(":", "").replace("-", "").replace("T", "-"),
		OS.get_process_id(),
	]
	record("session_start", "app=%s engine=%s platform=%s arch=%s" % [
		RakanVersion.APP_VERSION,
		RakanVersion.ENGINE_VERSION,
		OS.get_name(),
		Engine.get_architecture_name(),
	])

	if previous != "" and not ended_cleanly:
		record("previous_session_unclean", "الجلسة السابقة لم تُغلق بشكل نظيف (انهيار أو قتل من النظام)")
		record("previous_session_tail", _tail_of(previous, 30).replace("\n", " ⏎ "))

	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		tree.process_frame.connect(_on_first_frame, CONNECT_ONE_SHOT)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST:
			record("exit_clean", "WM_CLOSE_REQUEST")
		NOTIFICATION_APPLICATION_PAUSED:
			record("lifecycle", "paused (home / app switch)")
		NOTIFICATION_APPLICATION_RESUMED:
			record("lifecycle", "resumed")
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			record("lifecycle", "focus_out")
		NOTIFICATION_APPLICATION_FOCUS_IN:
			record("lifecycle", "focus_in")


func _on_first_frame() -> void:
	_first_frame_ms = Time.get_ticks_msec()
	record("first_frame", "interactive after %d ms" % _first_frame_ms)


func record(kind: String, message: String) -> void:
	var line := "%s [%s] %s\n" % [Time.get_datetime_string_from_system(true), kind, message]
	_append(CURRENT_LOG, line)


func heartbeat(note: String = "") -> void:
	record("heartbeat", "%s fps=%.0f mem=%.1fMB" % [
		note,
		Engine.get_frames_per_second(),
		float(OS.get_static_memory_usage()) / (1024.0 * 1024.0),
	])


func files() -> Array[String]:
	var out: Array[String] = []
	for path in [CURRENT_LOG, PREVIOUS_LOG]:
		if FileAccess.file_exists(path):
			out.append(path)
	return out


func build_report() -> String:
	var current := _read(CURRENT_LOG)
	var previous := _read(PREVIOUS_LOG)
	var mem := OS.get_memory_info()
	var lines: Array[String] = [
		"=== RakanWS crash report ===",
		"session: %s" % session_id,
		"app: %s · engine: %s · %s/%s" % [
			RakanVersion.APP_VERSION, RakanVersion.ENGINE_VERSION,
			OS.get_name(), Engine.get_architecture_name()],
		"device: %s · %d cores · %d MB total" % [
			OS.get_model_name(), OS.get_processor_count(), int(mem.get("total", 0)) / (1024 * 1024)],
		"first_frame_ms: %d" % _first_frame_ms,
		"",
		"--- current session (%d bytes) ---" % current.length(),
		_tail_of(current, 120),
		"",
		"--- previous session (%d bytes) ---" % previous.length(),
		_tail_of(previous, 80),
		"=== end ===",
	]
	return "\n".join(lines)


## Writes the report next to exported scenes so it can be shared off the device.
func save_report() -> String:
	DirAccess.make_dir_recursive_absolute(EXPORT_DIR)
	var path := "%s/crash_report_%s.txt" % [EXPORT_DIR, session_id]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(build_report())
	f.close()
	return path


func _rotate() -> void:
	if not FileAccess.file_exists(CURRENT_LOG):
		return
	var previous := FileAccess.open(PREVIOUS_LOG, FileAccess.WRITE)
	if previous != null:
		previous.store_string(_read(CURRENT_LOG))
		previous.close()
	DirAccess.remove_absolute(CURRENT_LOG)


func _append(path: String, text: String) -> void:
	if FileAccess.file_exists(path):
		var existing := FileAccess.open(path, FileAccess.READ)
		if existing != null and existing.get_length() > MAX_BYTES:
			existing.close()
			return  # stop growing; do not rotate mid-session and lose context
		if existing != null:
			existing.close()
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_string(text)
	f.close()


func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text


func _tail_of(text: String, line_count: int) -> String:
	var all := text.split("\n")
	if all.size() <= line_count:
		return text
	return "\n".join(all.slice(all.size() - line_count))
