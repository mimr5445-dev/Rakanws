## RakanWS version contract.
##
## Single source of truth for the application version and the scene-format
## version. `SCENE_SCHEMA_VERSION` is the version the runtime can execute.
## Never bump MAJOR without a migration tool in tools/validators/.
class_name RakanVersion
extends RefCounted

## Semantic version of the RakanWS application.
const APP_VERSION := "0.1.0"

## Godot engine version this project is pinned to (see ADR-0001).
const ENGINE_VERSION := "4.7.2"

## Scene format version understood by this runtime.
const SCENE_SCHEMA_VERSION := "1.0.0"

## Asset manifest format version.
const ASSET_MANIFEST_VERSION := "1.0.0"

## Returns true when the given schema version is executable by this build.
## Compatible = same MAJOR, MINOR <= our MINOR, any PATCH.
static func is_schema_compatible(version: String) -> bool:
	var a := _parse(version)
	var b := _parse(SCENE_SCHEMA_VERSION)
	if a.is_empty() or b.is_empty():
		return false
	if a[0] != b[0]:
		return false
	if a[1] > b[1]:
		return false
	return true

## Compares the running application version with a required minimum.
static func meets_min_app_version(required: String) -> bool:
	var a := _parse(APP_VERSION)
	var b := _parse(required)
	if b.is_empty():
		return true
	if a.is_empty():
		return false
	if a[0] != b[0]:
		return a[0] > b[0]
	if a[1] != b[1]:
		return a[1] > b[1]
	return a[2] >= b[2]

static func _parse(version: String) -> Array:
	if version.strip_edges() == "":
		return []
	var core := version.strip_edges().split("-")[0].split("+")[0]
	var parts := core.split(".")
	if parts.size() < 2:
		return []
	var out: Array = []
	for p in parts.slice(0, 3):
		if not p.is_valid_int():
			return []
		out.append(int(p))
	while out.size() < 3:
		out.append(0)
	return out
