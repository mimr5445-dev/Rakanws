#!/usr/bin/env python3
"""Fails if a file CI depends on is missing from the repository.

This exists because a broad .gitignore rule (`build/`) quietly excluded
`tools/build/*.sh` for three commits; CI then failed at a step whose script did
not exist (ERROR_LOG ERR-014). A cheap existence check turns that into an
immediate, obvious failure.
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

REQUIRED = [
    "project.godot",
    "export_presets.cfg",
    "icon.svg",
    "scenes/app/main_app.tscn",
    "scenes/app/diagnostics_screen.tscn",
    "scenes/studio/studio_screen.tscn",
    "scripts/app/app.gd",
    "scripts/app/project_store.gd",
    "scripts/app/diagnostics_screen.gd",
    "scripts/studio/studio_screen.gd",
    "scripts/studio/ui/ui_theme.gd",
    "scripts/core/version.gd",
    "scripts/core/event_system/event_schema.gd",
    "scripts/core/timeline/timeline.gd",
    "scripts/core/validation/scene_validator.gd",
    "scripts/core/scene_runtime/scene_runtime.gd",
    "scripts/core/asset_registry/asset_registry.gd",
    "tools/build/install_godot.sh",
    "tools/build/install_templates.sh",
    "tools/build/make_debug_keystore.sh",
    "tools/build/validate_scenes.gd",
    "tools/validators/validate_json.py",
    "tools/validators/check_asset_refs.py",
    "tools/validators/check_contracts.py",
    "tools/validators/check_docs_index.py",
    "tools/validators/check_workflows.py",
    "tools/validators/check_gdscript_variant.py",
    "tools/validators/check_android_plugin.py",
    "addons/rakan_android_bridge/plugin.cfg",
    "addons/rakan_android_bridge/plugin.gd",
    "addons/rakan_android_bridge/export_plugin.gd",
    "addons/rakan_android_bridge/android/settings.gradle",
    "addons/rakan_android_bridge/android/build.gradle",
    "addons/rakan_android_bridge/android/gradle.properties",
    "addons/rakan_android_bridge/android/bridge/build.gradle",
    "addons/rakan_android_bridge/android/bridge/consumer-rules.pro",
    "addons/rakan_android_bridge/android/bridge/src/main/AndroidManifest.xml",
    "addons/rakan_android_bridge/android/bridge/src/main/java/studio/rakan/ws/bridge/RakanAndroidBridge.java",
    "tools/build/audit_inventory.py",
    "tools/build/fetch_godot_into_repo.sh",
    "_godot/README.md",
    "tools/build/local_check.sh",
    "tools/build/install_android_template.py",
    "scripts/app/crash_log.gd",
    "scripts/app/file_sharing.gd",
    "docs/PHONE_DEVELOPMENT.md",
    "docs/operations/HANDOFF_2026-12-06_ENVIRONMENT.md",
    "tests/run_tests.gd",
    "tests/framework/test_case.gd",
    "demo_scenarios/vertical_slice_01.json",
    "schemas/scenarios/scene.schema.json",
    "schemas/assets/pack.schema.json",
    "resources/fonts/Cairo-Regular.ttf",
    "resources/fonts/Cairo-Bold.ttf",
    ".github/workflows/ci.yml",
]


def main() -> int:
    missing = [p for p in REQUIRED if not (ROOT / p).is_file()]
    empty = [p for p in REQUIRED if (ROOT / p).is_file() and (ROOT / p).stat().st_size == 0]

    print(f"Required files: {len(REQUIRED) - len(missing)}/{len(REQUIRED)} present")
    for p in missing:
        print(f"  MISSING: {p}", file=sys.stderr)
    for p in empty:
        print(f"  EMPTY: {p}", file=sys.stderr)

    if missing or empty:
        print("RESULT: FAIL", file=sys.stderr)
        print("If a file exists locally but is missing here, check .gitignore.", file=sys.stderr)
        return 1
    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
