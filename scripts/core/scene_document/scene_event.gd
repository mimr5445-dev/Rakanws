## SceneEvent — one typed, timed instruction in the scene timeline.
##
## Events are DATA. They are dispatched through EventHandlers (scripts/core/event_system/),
## a closed table of known types. An unknown type must fail validation, never fall
## through to execution.
##
## Common fields: id, type, time_ms, target, depends_on, track, params.
class_name SceneEvent
extends RefCounted

var id: String = ""
var type: String = ""
var time_ms: int = 0
var target: String = ""
var depends_on: Array[String] = []
var track: String = ""
var params: Dictionary = {}


static func from_dict(data: Dictionary) -> SceneEvent:
	var e := SceneEvent.new()
	e.id = String(data.get("id", ""))
	e.type = String(data.get("type", ""))
	e.time_ms = int(data.get("time_ms", 0))
	e.target = String(data.get("target", ""))
	e.track = String(data.get("track", ""))
	if data.get("depends_on") is Array:
		for d in data["depends_on"]:
			e.depends_on.append(String(d))
	if data.get("params") is Dictionary:
		e.params = (data["params"] as Dictionary).duplicate(true)
	return e


func to_dict() -> Dictionary:
	return {
		"id": id,
		"type": type,
		"time_ms": time_ms,
		"target": target,
		"depends_on": depends_on,
		"track": track,
		"params": params,
	}
