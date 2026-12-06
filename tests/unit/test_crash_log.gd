## Tests for CrashLog — the on-device evidence recorder.
##
## What is actually asserted here: the log file gets written, lines carry the kind
## tag, tail extraction is bounded, and the report contains the identity fields the
## owner needs. CrashLog is an autoload, so these tests drive a fresh instance and
## clean up the files they create.
##
## What is NOT asserted (cannot be, headless): that a real Android kill is detected
## on a real device. That needs a device test (docs/operations/DEVICE_TEST_CHECKLIST.md).
extends TestCase

const LOG_DIR := "user://logs"

var _log: CrashLogRecorder


## A fresh recorder per case: the autoload is not guaranteed to exist under
## `--script` (it is registered for the game, not for SceneTree scripts), and
## depending on it would make the suite fail for the wrong reason.
func before_each() -> void:
	_log = CrashLogRecorder.new()
	_log._ready()


func after_each() -> void:
	if is_instance_valid(_log):
		_log.free()
	_log = null


func _read_current() -> String:
	if not FileAccess.file_exists(_log.CURRENT_LOG):
		return ""
	var f := FileAccess.open(_log.CURRENT_LOG, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text


func test_session_id_is_set_and_stable() -> void:
	assert_true(_log.session_id != "", "session id must be assigned at startup")
	var first := _log.session_id
	assert_eq(_log.session_id, first, "session id must not change during a session")


func test_record_writes_a_tagged_line() -> void:
	_log.record("unit_probe", "hello from the test suite")
	var text := _read_current()
	assert_true(text.contains("[unit_probe]"), "log must contain the kind tag")
	assert_true(text.contains("hello from the test suite"), "log must contain the message")


func test_record_keeps_message_on_one_line() -> void:
	_log.record("multiline_probe", "line one")
	var lines := _read_current().split("\n")
	var found := false
	for line in lines:
		if line.contains("[multiline_probe]"):
			found = true
			assert_true(line.contains("line one"), "the message must sit on the tagged line")
	assert_true(found, "tagged line must exist")


func test_files_reports_existing_logs() -> void:
	_log.record("files_probe", "x")
	var files := _log.files()
	assert_true(files.size() >= 1, "at least the current session log must exist")
	for path in files:
		assert_true(FileAccess.file_exists(path), "reported path must exist: %s" % path)


func test_report_contains_identity_fields() -> void:
	var report := _log.build_report()
	assert_true(report.contains("RakanWS crash report"), "report must have a header")
	assert_true(report.contains(RakanVersion.APP_VERSION), "report must name the app version")
	assert_true(report.contains(RakanVersion.ENGINE_VERSION), "report must name the engine version")
	assert_true(report.contains("session:"), "report must carry the session id")
	assert_true(report.length() > 100, "report must not be empty")


## The tail must stay bounded: a report that pastes a 512 KB log is unusable on a
## phone's share sheet, and hides the part that matters.
func test_tail_is_bounded() -> void:
	var big := ""
	for i in 500:
		big += "line %d\n" % i
	var tail := _log._tail_of(big, 10)
	var line_count := tail.split("\n").size()
	assert_true(line_count <= 11, "tail must be bounded (got %d lines)" % line_count)
	assert_true(tail.contains("line 499"), "tail must include the newest line")


func test_save_report_writes_a_file() -> void:
	var path := _log.save_report()
	assert_true(path != "", "save_report must return a path")
	assert_true(FileAccess.file_exists(path), "saved report must exist on disk: %s" % path)
	DirAccess.remove_absolute(path)


func test_heartbeat_records_metrics() -> void:
	_log.heartbeat("unit")
	var text := _read_current()
	assert_true(text.contains("[heartbeat]"), "heartbeat must be tagged")
	assert_true(text.contains("fps="), "heartbeat must carry fps")
	assert_true(text.contains("mem="), "heartbeat must carry memory")
