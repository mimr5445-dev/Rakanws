## Validation report — the only structure produced by validators.
##
## Contract:
##   - `issues` is an Array of Dictionaries: { severity, code, path, message }
##   - severity is "error" | "warning"
##   - `path` uses JSON-pointer-ish notation ("events[3].params.speed_mps")
## Consumed by: SceneValidator, Studio UI (issue list), tests, CI gate.
class_name ValidationReport
extends RefCounted

const SEVERITY_ERROR := "error"
const SEVERITY_WARNING := "warning"

var issues: Array[Dictionary] = []


func error(code: String, path: String, message: String) -> void:
	issues.append({"severity": SEVERITY_ERROR, "code": code, "path": path, "message": message})


func warning(code: String, path: String, message: String) -> void:
	issues.append({"severity": SEVERITY_WARNING, "code": code, "path": path, "message": message})


func merge(other: ValidationReport) -> void:
	issues.append_array(other.issues)


func is_valid() -> bool:
	return count_errors() == 0


func count_errors() -> int:
	var n := 0
	for i in issues:
		if i["severity"] == SEVERITY_ERROR:
			n += 1
	return n


func count_warnings() -> int:
	return issues.size() - count_errors()


func first_error_code() -> String:
	for i in issues:
		if i["severity"] == SEVERITY_ERROR:
			return i["code"]
	return ""


## Human readable summary, safe to show on a phone screen.
func summary() -> String:
	if issues.is_empty():
		return "صالح: لا توجد مشاكل."
	var lines: Array[String] = []
	lines.append("%d خطأ، %d تحذير" % [count_errors(), count_warnings()])
	for i in issues:
		lines.append("[%s] %s — %s (%s)" % [i["severity"], i["code"], i["message"], i["path"]])
	return "\n".join(lines)


func to_dict_array() -> Array:
	return issues.duplicate(true)
