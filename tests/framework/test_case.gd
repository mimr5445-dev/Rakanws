## Minimal, dependency-free test base class.
##
## Why not an addon: Constitution forbids adding external dependencies before the
## core is proven (Art. 5 / ADR-0001). This harness is ~100 lines and sufficient.
##
## Usage:
##   class TestFoo extends "res://tests/framework/test_case.gd"
##   func test_something() -> void:
##       self.assert_eq(1, 1, "one is one")
class_name TestCase
extends RefCounted

var failures: Array[String] = []
var assertions: int = 0
var _current_test: String = ""


func begin_test(name: String) -> void:
	_current_test = name


## Lifecycle hooks — override in a test class when needed.
func before_each() -> void:
	pass


func after_each() -> void:
	pass


func after_all() -> void:
	pass


func fail(message: String) -> void:
	failures.append("%s: %s" % [_current_test, message])


func assert_true(condition: bool, message: String = "") -> bool:
	assertions += 1
	if not condition:
		fail("%s (expected true)" % message)
		return false
	return true


func assert_false(condition: bool, message: String = "") -> bool:
	return assert_true(not condition, message)


func assert_eq(actual, expected, message: String = "") -> bool:
	assertions += 1
	var ok := _deep_eq(actual, expected)
	if not ok:
		fail("%s — expected <%s>, got <%s>" % [message, str(expected), str(actual)])
	return ok


func assert_ne(actual, unexpected, message: String = "") -> bool:
	assertions += 1
	if _deep_eq(actual, unexpected):
		fail("%s — value should differ from <%s>" % [message, str(unexpected)])
		return false
	return true


func assert_almost(actual: float, expected: float, epsilon: float = 0.001, message: String = "") -> bool:
	assertions += 1
	if absf(actual - expected) > epsilon:
		fail("%s — expected ~%f, got %f" % [message, expected, actual])
		return false
	return true


func assert_not_null(value, message: String = "") -> bool:
	assertions += 1
	if value == null:
		fail("%s — value is null" % message)
		return false
	return true


func assert_null(value, message: String = "") -> bool:
	assertions += 1
	if value != null:
		fail("%s — expected null, got %s" % [message, str(value)])
		return false
	return true


## Asserts that a validation report has the given error code.
func assert_has_error(report: ValidationReport, code: String, message: String = "") -> bool:
	assertions += 1
	if report == null:
		fail("%s — report is null" % message)
		return false
	for issue in report.issues:
		if issue["severity"] == "error" and issue["code"] == code:
			return true
	var codes: Array[String] = []
	for issue in report.issues:
		codes.append(String(issue["code"]))
	fail("%s — expected error '%s', got %s" % [message, code, str(codes)])
	return false


func assert_valid(report: ValidationReport, message: String = "") -> bool:
	assertions += 1
	if report == null or not report.is_valid():
		var detail := "null report" if report == null else report.summary()
		fail("%s — expected valid report. %s" % [message, detail])
		return false
	return true


func _deep_eq(a, b) -> bool:
	if typeof(a) == typeof(b):
		if a is float and b is float:
			return absf(a - b) < 0.00001
		return a == b
	if (a is int and b is float) or (a is float and b is int):
		return absf(float(a) - float(b)) < 0.00001
	return false


func tests_passed() -> bool:
	return failures.is_empty()
