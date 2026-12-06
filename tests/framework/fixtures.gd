## Shared test fixtures: a small, valid asset pack tree + scene builders.
## Fixtures live in user:// so tests never pollute res:// or depend on demo content.
class_name Fixtures
extends RefCounted


## Stable fixture root (one per process, rewritten idempotently).
const FIXTURE_ROOT := "user://rakan_test_packs"


## Creates the fixture asset pack root with one asset of each relevant type.
## Idempotent: safe to call from every test. Clean up with cleanup() only when a
## test needs to prove isolation (e.g. duplicate-id detection).
static func make_pack_root() -> String:
	var root := FIXTURE_ROOT
	DirAccess.make_dir_recursive_absolute(root + "/core_pack")
	var manifest := {
		"manifest_version": "1.0.0",
		"pack_id": "core_pack",
		"display_name": "Test Core Pack",
		"assets": [
			{
				"id": "vehicle.test_tank",
				"type": "vehicle",
				"display_name": "Test Tank",
				"version": "1.0.0",
				"representation": {"kind": "box", "size": [2.0, 1.0, 3.0], "color": "#7f8c8d"},
				"attachment_points": {"muzzle": [0.0, 0.8, 1.6], "turret": [0.0, 1.0, 0.0]},
				"capabilities": {"movable": true, "can_shoot": true},
				"animations": {"recoil": {"type": "recoil", "amount": 0.1}},
				"properties": {"max_speed_mps": 8.0},
			},
			{
				"id": "character.test_actor",
				"type": "character",
				"display_name": "Test Actor",
				"representation": {"kind": "capsule", "radius": 0.35, "height": 1.7},
				"attachment_points": {"hand": [0.3, 1.1, 0.0]},
				"animations": {"bob": {"type": "bob", "duration_ms": 400, "amount": 0.05}},
			},
			{
				"id": "environment.test_ground",
				"type": "environment",
				"representation": {"kind": "plane", "size": [50, 50], "color": "#2a2f35"},
			},
			{
				"id": "effect.test_muzzle",
				"type": "effect",
				"display_name": "Muzzle Flash",
				"properties": {"preset": "muzzle", "duration_ms": 200, "color": "#ffd27f"},
			},
			{
				"id": "effect.test_impact",
				"type": "effect",
				"properties": {"preset": "explosion", "duration_ms": 800, "color": "#ff8844"},
			},
			{
				"id": "sound.test_shot",
				"type": "sound",
				"display_name": "Test Shot",
				"media": "",
			},
			{
				"id": "camera.test_orbit",
				"type": "camera_shot",
				"display_name": "Slow Orbit",
				"animations": {"run": {"mode": "orbit", "type": "move", "duration_ms": 1500, "offset": [0, 4, 8]}},
			},
			{
				"id": "transition.test_fade",
				"type": "transition",
				"display_name": "Fade",
			},
		],
	}
	_write_json(root + "/core_pack/pack.json", manifest)
	return root


static func cleanup(root: String) -> void:
	_remove_dir(root)


static func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		DirAccess.remove_absolute("%s/%s" % [path, f])
	for sub in dir.get_directories():
		_remove_dir("%s/%s" % [path, sub])
	DirAccess.remove_absolute(path)


static func _write_json(path: String, data) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  ", false))
	f.close()


## Registry over the FIXTURE packs (asset ids like `vehicle.test_tank`).
## Used by unit tests that must not depend on shipped content.
static func make_registry() -> AssetRegistry:
	var reg := AssetRegistry.new()
	reg.load_packs(make_pack_root())
	return reg


## Registry over the SHIPPED packs in res://content/asset_packs.
## Used by integration/scenario tests and anything that runs the demo scene.
static func make_content_registry() -> AssetRegistry:
	var reg := AssetRegistry.new()
	reg.load_packs("res://content/asset_packs")
	return reg


## A minimal valid scene_dict using the fixture assets.
static func minimal_scene_dict() -> Dictionary:
	return {
		"schema_version": "1.0.0",
		"scene_id": "test_scene",
		"title": "Test Scene",
		"duration_ms": 6000,
		"engine_min_version": "0.1.0",
		"assets": {
			"vehicle.test_tank": {"version": "1.0.0", "required": true},
		},
		"instances": [
			{
				"id": "tank_a",
				"asset": "vehicle.test_tank",
				"position": [0, 0.5, 0],
				"rotation": [0, 0, 0],
			},
		],
		"events": [
			{"id": "e1", "type": "move_to", "time_ms": 500, "target": "tank_a",
			 "params": {"position": [0, 0.5, 8], "duration_ms": 2000}},
		],
		"settings": {
			"camera": {"mode": "follow", "target": "tank_a", "fov": 55.0},
		},
	}

