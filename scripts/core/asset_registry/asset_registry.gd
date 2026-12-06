## AssetRegistry — discovers asset packs and answers "what is asset X?".
##
## Contract:
##   load_packs(root: String) -> ValidationReport
##   get(id: String) -> AssetDefinition        (null when unknown)
##   has(id) -> bool
##   require(id) -> AssetDefinition            (asserts, for runtime use)
##   ids_of_type(type) -> PackedStringArray
##   all() -> Array[AssetDefinition]
##
## A pack is a directory under `res://content/asset_packs/<pack_id>/` containing
## `pack.json`. Adding an asset NEVER requires touching the engine: drop a pack
## in, the registry discovers it (deterministic order: sorted by pack_id, then id).
class_name AssetRegistry
extends RefCounted

const PACK_ROOT := "res://content/asset_packs"
const PACK_MANIFEST := "pack.json"
const PACK_MANIFEST_VERSION := "1.0.0"

var _assets: Dictionary = {}      # id -> AssetDefinition
var _packs: Dictionary = {}       # pack_id -> Dictionary (raw manifest)
var _load_report: ValidationReport = ValidationReport.new()


## Discovers and loads every pack under `root`. Idempotent: call again to reload.
func load_packs(root: String = PACK_ROOT) -> ValidationReport:
	_assets.clear()
	_packs.clear()
	_load_report = ValidationReport.new()

	var dir := DirAccess.open(root)
	if dir == null:
		_load_report.error("ASSET_PACK_ROOT_MISSING", root, "Asset pack root not found: %s" % root)
		return _load_report

	var pack_dirs: Array[String] = []
	for name in dir.get_directories():
		pack_dirs.append(name)
	pack_dirs.sort()

	for pack_name in pack_dirs:
		var manifest_path := "%s/%s/%s" % [root, pack_name, PACK_MANIFEST]
		if not FileAccess.file_exists(manifest_path):
			_load_report.warning("ASSET_PACK_NO_MANIFEST", manifest_path, "Directory has no %s; ignored." % PACK_MANIFEST)
			continue
		_load_pack(pack_name, manifest_path)

	return _load_report


func _load_pack(pack_name: String, manifest_path: String) -> void:
	var parsed := _read_json(manifest_path)
	if parsed.has("error"):
		_load_report.error("ASSET_PACK_BAD_JSON", manifest_path, String(parsed["error"]))
		return
	var manifest: Dictionary = parsed["data"]
	if not manifest.has("assets") or not (manifest["assets"] is Array):
		_load_report.error("ASSET_PACK_NO_ASSETS", manifest_path, "Manifest has no assets array.")
		return

	var pack_id := String(manifest.get("pack_id", pack_name))
	var manifest_version := String(manifest.get("manifest_version", PACK_MANIFEST_VERSION))
	if not RakanVersion.is_schema_compatible(manifest_version):
		_load_report.error(
			"ASSET_PACK_VERSION_UNSUPPORTED",
			manifest_path,
			"Manifest version %s is not compatible with %s." % [manifest_version, PACK_MANIFEST_VERSION]
		)
		return

	_packs[pack_id] = manifest

	for raw in manifest["assets"]:
		if not (raw is Dictionary):
			_load_report.error("ASSET_ENTRY_NOT_OBJECT", manifest_path, "Asset entry is not an object.")
			continue
		var asset := AssetDefinition.from_dict(raw, pack_id)
		var ctx := "%s#%s" % [pack_name, asset.id]
		if asset.id.strip_edges() == "":
			_load_report.error("ASSET_ID_MISSING", ctx, "Asset has no id.")
			continue
		if asset.type == "":
			_load_report.error("ASSET_TYPE_MISSING", ctx, "Asset %s has no type." % asset.id)
			continue
		if not AssetDefinition.KNOWN_TYPES.has(asset.type):
			_load_report.warning(
				"ASSET_TYPE_UNKNOWN", ctx,
				"Asset type '%s' is not a known type. It will not render." % asset.type
			)
		if _assets.has(asset.id):
			_load_report.error(
				"ASSET_ID_DUPLICATE", ctx,
				"Asset id '%s' is declared twice (also in pack '%s')." % [asset.id, _assets[asset.id].pack_id]
			)
			continue
		if asset.engine_min_version != "" and not _engine_ok(asset.engine_min_version):
			_load_report.error(
				"ASSET_ENGINE_INCOMPATIBLE", ctx,
				"Asset requires app >= %s, running %s." % [asset.engine_min_version, RakanVersion.APP_VERSION]
			)
			continue
		_assets[asset.id] = asset

	# dependency resolution (after all assets of all packs are known)
	for asset_id in _assets.keys():
		var asset: AssetDefinition = _assets[asset_id]
		for dep in asset.dependencies:
			if not _assets.has(dep):
				_load_report.error(
					"ASSET_DEPENDENCY_MISSING", "%s#%s" % [asset.pack_id, asset_id],
					"Depends on missing asset '%s'." % dep
				)


func _engine_ok(min_version: String) -> bool:
	return RakanVersion.meets_min_app_version(min_version)


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"error": "Cannot open %s (err %d)" % [path, FileAccess.get_open_error()]}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		return {"error": "JSON parse error at line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if not (json.data is Dictionary):
		return {"error": "Top-level JSON value is not an object."}
	return {"data": json.data}


func has(id: String) -> bool:
	return _assets.has(id)


func get_asset(id: String) -> AssetDefinition:
	return _assets.get(id, null)


func all() -> Array[AssetDefinition]:
	var ids := _assets.keys()
	ids.sort()
	var out: Array[AssetDefinition] = []
	for id in ids:
		out.append(_assets[id])
	return out


func ids_of_type(type: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id in _sorted_ids():
		if _assets[id].type == type:
			out.append(id)
	return out


func pack_ids() -> PackedStringArray:
	var ids := _packs.keys()
	ids.sort()
	return PackedStringArray(ids)


func load_report() -> ValidationReport:
	return _load_report


func asset_count() -> int:
	return _assets.size()


func _sorted_ids() -> Array:
	var ids := _assets.keys()
	ids.sort()
	return ids
