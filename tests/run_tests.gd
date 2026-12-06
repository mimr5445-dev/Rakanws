## Headless test runner.
##
##   godot --headless --path . --script tests/run_tests.gd
##
## Discovers every tests/**/test_*.gd that extends TestCase, instantiates it,
## calls every method whose name starts with "test_", and reports.
## Exit code: 0 all passed, 1 failures, 2 harness error.
extends SceneTree

const SUITE_DIRS := ["res://tests/unit", "res://tests/integration", "res://tests/scenarios"]

var _total := 0
var _passed := 0
var _failed := 0
var _assertions := 0
var _failure_lines: Array[String] = []


func _init() -> void:
	print("\n╔══════════════════════════════════════════════╗")
	print("║  RakanWS — headless test suite               ║")
	print("╚══════════════════════════════════════════════╝")

	var files: Array[String] = []
	for dir in SUITE_DIRS:
		_collect(dir, files)
	files.sort()

	if files.is_empty():
		printerr("No test files found.")
		quit(2)
		return

	for path in files:
		_run_file(path)

	print("\n──────────────────────────────────────────────")
	print("Suites: %d  Tests: %d  Passed: %d  Failed: %d  Assertions: %d"
		% [files.size(), _total, _passed, _failed, _assertions])
	if _failed > 0:
		print("\nFAILURES:")
		for line in _failure_lines:
			print("  x " + line)
			# Annotations are the only channel readable through the Actions API
			# when the raw log host is unreachable (it is in the bootstrap env).
			print("::error title=Test %d::%s" % [i_ann(), line.replace("\n", " | ")])
	print("RESULT: %s" % ("PASS" if _failed == 0 else "FAIL"))
	print("──────────────────────────────────────────────\n")
	quit(0 if _failed == 0 else 1)


var _ann_index := 0


func i_ann() -> int:
	_ann_index += 1
	return _ann_index


func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			out.append("%s/%s" % [dir_path, f])
	for sub in dir.get_directories():
		_collect("%s/%s" % [dir_path, sub], out)


func _run_file(path: String) -> void:
	var script = load(path)
	if script == null:
		printerr("Cannot load test file: %s" % path)
		_failed += 1
		_failure_lines.append("%s — cannot load" % path)
		return

	# Typed as TestCase (not inferred) so the members below are known at parse time.
	var instance: TestCase = script.new() as TestCase
	if instance == null:
		printerr("Not a TestCase: %s" % path)
		_failed += 1
		_failure_lines.append("%s — not a TestCase" % path)
		return

	var methods: Array[String] = []
	for m in instance.get_method_list():
		var name: String = m["name"]
		if name.begins_with("test_") and not methods.has(name):
			methods.append(name)
	methods.sort()

	var file_failures_before: int = instance.failures.size()
	for method_name in methods:
		_total += 1
		instance.begin_test("%s::%s" % [path.get_file().get_basename(), method_name])
		var before_assertions: int = instance.assertions
		var before_failures: int = instance.failures.size()
		instance.before_each()
		instance.call(method_name)
		instance.after_each()
		_assertions += instance.assertions - before_assertions
		if instance.failures.size() > before_failures:
			_failed += 1
			for i in range(before_failures, instance.failures.size()):
				_failure_lines.append(instance.failures[i])
			print("  ✗ %s::%s" % [path.get_file().get_basename(), method_name])
		else:
			_passed += 1
			print("  ✓ %s::%s" % [path.get_file().get_basename(), method_name])

	instance.after_all()
