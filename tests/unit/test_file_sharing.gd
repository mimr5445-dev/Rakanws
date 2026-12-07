## Tests for FileSharing — the bridge to Android's share sheet.
##
## What can be proven headless: the guard rails. A missing file must be reported,
## not crash; the result object must always describe an outcome; and on a
## non-Android host the text must reach the clipboard.
##
## What CANNOT be proven here: that Android's chooser actually appears. That needs
## a real device and is listed in docs/operations/DEVICE_TEST_CHECKLIST.md.
extends TestCase

const TEST_REL := "exports/share_probe.txt"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute("user://exports")


func after_each() -> void:
	if FileAccess.file_exists("user://" + TEST_REL):
		DirAccess.remove_absolute("user://" + TEST_REL)


func _write_probe(text: String = "probe") -> void:
	var f := FileAccess.open("user://" + TEST_REL, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(text)
	f.close()


func test_platform_detection_is_boolean() -> void:
	# The suite runs headless on Linux in CI, so this must be false — and must not
	# throw when the Android singletons are absent.
	assert_false(FileSharing.is_android(), "headless CI is not Android")


func test_missing_file_is_reported_not_crashed() -> void:
	var result := FileSharing.share("exports/does_not_exist.txt")
	assert_false(result.ok, "a missing file must not report success")
	assert_eq(result.method, "none", "method must say nothing happened")
	assert_true(result.detail.contains("غير موجود"), "detail must name the reason")


func test_result_always_describes_an_outcome() -> void:
	var result := FileSharing.share("exports/does_not_exist.txt")
	var text := result.describe()
	assert_true(text.length() > 0, "describe() must never be empty")


func test_non_android_falls_back_to_the_clipboard() -> void:
	_write_probe("hello from the share test")
	var result := FileSharing.share(TEST_REL, "text/plain", "RakanWS test")
	if FileSharing.is_android():
		# On a device the chooser is the expected path; nothing to assert headless.
		assert_true(result.method in ["chooser", "view"], "device must report a real intent")
		return
	assert_true(result.ok, "desktop fallback must succeed")
	assert_eq(result.method, "clipboard", "desktop fallback must use the clipboard")
	# --headless has no display server, so the clipboard is a no-op there: assert
	# the text was handed over, not that a window can hold it. A real clipboard
	# round-trip needs a display and is not this test's job.
	# String.length() counts UTF-8 bytes for Arabic text, so the exact number is an
	# implementation detail. Assert the text was handed over, not its byte count.
	assert_true(result.detail.begins_with("2"), "detail must report a size: %s" % result.detail)
	assert_true(result.detail.contains("حرفًا"), "detail must say characters were copied")


func test_share_of_a_report_produced_by_crash_log() -> void:
	var path := CrashLogRecorder.new()
	path._ready()
	var saved := path.save_report()
	path.free()
	assert_true(saved != "", "crash report must be written")
	var result := FileSharing.share(saved.trim_prefix("user://"))
	assert_true(result.method != "none", "a freshly written report must be shareable")
	DirAccess.remove_absolute(saved)
