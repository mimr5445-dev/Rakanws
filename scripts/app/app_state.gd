## AppState — process-wide, non-persistent UI state shared between screens.
##
## Kept deliberately tiny. Anything worth keeping across launches belongs in
## ProjectStore (user://projects), not here.
extends Node

var registry: AssetRegistry = null
var registry_report: ValidationReport = null
var last_scene_path: String = ""

## Rolling performance samples (ms) collected by the studio viewport.
var frame_samples: Array[float] = []
const MAX_SAMPLES := 240


func sample_frame(delta_ms: float) -> void:
	frame_samples.append(delta_ms)
	if frame_samples.size() > MAX_SAMPLES:
		frame_samples.pop_front()


func average_frame_ms() -> float:
	if frame_samples.is_empty():
		return 0.0
	var total := 0.0
	for s in frame_samples:
		total += s
	return total / float(frame_samples.size())


func fps_estimate() -> float:
	var avg := average_frame_ms()
	return 0.0 if avg <= 0.0 else 1000.0 / avg


func reset_samples() -> void:
	frame_samples.clear()
