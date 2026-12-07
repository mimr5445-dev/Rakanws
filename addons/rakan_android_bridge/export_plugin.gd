@tool
extends EditorExportPlugin

const ADDON_RELATIVE_AAR := "rakan_android_bridge/bin/RakanAndroidBridge-%s.aar"

func _get_name() -> String:
	return "RakanAndroidBridge"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _get_android_libraries(_platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
	var build_variant := "debug" if debug else "release"
	var addon_relative_path := ADDON_RELATIVE_AAR % build_variant
	var absolute_path := ProjectSettings.globalize_path("res://addons/" + addon_relative_path)
	if not FileAccess.file_exists(absolute_path):
		push_error("RakanAndroidBridge AAR is missing: " + absolute_path + ". Build it before Android export.")
		return PackedStringArray()
	return PackedStringArray([addon_relative_path])
