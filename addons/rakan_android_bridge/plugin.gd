@tool
extends EditorPlugin

const BridgeExportPlugin = preload("res://addons/rakan_android_bridge/export_plugin.gd")

var _bridge_export_plugin: EditorExportPlugin

func _enter_tree() -> void:
	_bridge_export_plugin = BridgeExportPlugin.new()
	add_export_plugin(_bridge_export_plugin)

func _exit_tree() -> void:
	if _bridge_export_plugin != null:
		remove_export_plugin(_bridge_export_plugin)
		_bridge_export_plugin = null
