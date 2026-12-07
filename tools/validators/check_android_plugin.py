#!/usr/bin/env python3
"""Validate the minimal Godot Android v2 plugin and, optionally, its built AAR."""
from __future__ import annotations

import argparse
import sys
import zipfile
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT / "addons/rakan_android_bridge"
PLUGIN_NAME = "RakanAndroidBridge"
JAVA_CLASS = "studio.rakan.ws.bridge.RakanAndroidBridge"
MANIFEST = ADDON / "android/bridge/src/main/AndroidManifest.xml"
JAVA_SOURCE = ADDON / "android/bridge/src/main/java/studio/rakan/ws/bridge/RakanAndroidBridge.java"
EXPORT_SCRIPT = ADDON / "export_plugin.gd"


def fail(message: str) -> int:
    print(f"ERROR: {message}", file=sys.stderr)
    return 1


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--aar", type=Path, help="also inspect the built Android archive")
    args = parser.parse_args()

    try:
        root = ET.parse(MANIFEST).getroot()
    except (OSError, ET.ParseError) as exc:
        return fail(f"invalid plugin AndroidManifest.xml: {exc}")

    android_ns = "{http://schemas.android.com/apk/res/android}"
    metadata = root.findall("./application/meta-data")
    expected_name = f"org.godotengine.plugin.v2.{PLUGIN_NAME}"
    if not any(
        item.get(android_ns + "name") == expected_name
        and item.get(android_ns + "value") == JAVA_CLASS
        for item in metadata
    ):
        return fail("manifest does not register the expected Godot plugin v2 initializer")

    java = JAVA_SOURCE.read_text(encoding="utf-8")
    for token in ("extends GodotPlugin", "getPluginName()", f'"{PLUGIN_NAME}"', "@UsedByGodot", "getBridgeVersion()"):
        if token not in java:
            return fail(f"Java initializer is missing expected token: {token}")

    export_script = EXPORT_SCRIPT.read_text(encoding="utf-8")
    if "_get_android_libraries" not in export_script or "RakanAndroidBridge-%s.aar" not in export_script:
        return fail("Godot export plugin does not register the local debug/release AAR")

    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    plugin_cfg = (ADDON / "plugin.cfg").read_text(encoding="utf-8")
    gradle = (ADDON / "android/bridge/build.gradle").read_text(encoding="utf-8")
    gradle_properties = (ADDON / "android/gradle.properties").read_text(encoding="utf-8")
    required_project_entry = 'enabled=PackedStringArray("res://addons/rakan_android_bridge/plugin.cfg")'
    if required_project_entry not in project or 'script="plugin.gd"' not in plugin_cfg:
        return fail("the editor plugin is not enabled or its entry script is missing")
    if "org.godotengine:godot:4.7.2.stable" not in gradle:
        return fail("AAR must compile against the project's pinned Godot 4.7.2 API")
    if "android.useAndroidX=true" not in gradle_properties:
        return fail("AAR build must enable AndroidX for Godot's Android API dependency")

    if args.aar:
        aar = args.aar if args.aar.is_absolute() else ROOT / args.aar
        if not aar.is_file() or aar.stat().st_size == 0:
            return fail(f"built AAR is missing or empty: {aar}")
        try:
            with zipfile.ZipFile(aar) as archive:
                names = set(archive.namelist())
                if "AndroidManifest.xml" not in names or "classes.jar" not in names:
                    return fail("AAR must contain AndroidManifest.xml and classes.jar")
                with zipfile.ZipFile(archive.open("classes.jar")) as classes:
                    class_entry = JAVA_CLASS.replace(".", "/") + ".class"
                    if class_entry not in classes.namelist():
                        return fail(f"AAR classes.jar is missing {class_entry}")
        except (OSError, zipfile.BadZipFile) as exc:
            return fail(f"cannot inspect AAR {aar}: {exc}")
        print(f"AAR verified: {aar.relative_to(ROOT) if aar.is_relative_to(ROOT) else aar} ({aar.stat().st_size} bytes)")

    print("Android plugin source/metadata: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
