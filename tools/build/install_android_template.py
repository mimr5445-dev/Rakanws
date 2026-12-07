#!/usr/bin/env python3
"""Installs Godot's Android *Gradle* build template into the project.

Why this exists instead of `godot --install-android-build-template`:
on 4.7.2 headless that command blocks forever inside `scan_changes()` with no
output and ignores SIGTERM (ERR-019). The operation itself is a plain file copy,
so we do the copy ourselves, exactly as the engine does it, without the editor.

What the engine does (editor/export/export_template_manager.cpp,
install_android_template_from_file), and what we reproduce:

  1. android/build/            <- contents of android_source.zip from the export
                                 templates directory (the preset default)
  2. android/build/.gdignore   <- empty, so Godot does not scan the tree
  3. android/.build_version    <- the template identifier; must equal
                                 GODOT_VERSION_FULL_CONFIG (e.g. 4.7.2.stable — note:
                                 the .official.<hash> part is NOT included)
                                 or the export refuses with a version mismatch

Exit codes: 0 ok (or already installed and identical), 2 cannot find the source
template, 3 write failure.
"""
from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# ExportTemplateManager::get_android_build_directory() returns
# `<gradle_build_directory>/build`, and an empty preset value means
# `res://android/build`. The template must therefore land in android/build/.
BUILD_DIR = ROOT / "android" / "build"
BUILD_VERSION_FILE = ROOT / "android" / ".build_version"


def template_dir() -> Path:
    version = os.environ.get("GODOT_VERSION", "4.7.2")
    channel = os.environ.get("GODOT_CHANNEL", "stable")
    home = Path(os.environ.get("HOME", str(Path.home())))
    return home / ".local/share/godot/export_templates" / f"{version}.{channel}"


def godot_identifier() -> str:
    """GODOT_VERSION_FULL_CONFIG, read from the engine itself so it cannot drift."""
    exe = os.environ.get("GODOT", "godot")
    try:
        out = subprocess.run([exe, "--version"], capture_output=True, text=True,
                             check=False, timeout=60).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        out = ""
    # `godot --version` prints "4.7.2.stable.official.ed1daf0bf", but the
    # identifier the exporter compares against is GODOT_VERSION_FULL_CONFIG,
    # which in an official build is just "4.7.2.stable" — the build hash is not
    # part of it. Keeping the hash makes the export fail with
    # "Android build version mismatch".
    m = re.match(r"^(\d+\.\d+\.\d+\.[a-z0-9_]+)", out)
    if m:
        return m.group(1)
    # Fallback: the version string is embedded in the run directory name.
    return out or "unknown"


def main() -> int:
    src = template_dir() / "android_source.zip"
    if not src.is_file():
        print(f"::error title=NoTemplate::android_source.zip not found at {src}", file=sys.stderr)
        print("Install the pinned export templates first (tools/build/install_templates.sh).",
              file=sys.stderr)
        return 2

    identifier = godot_identifier()
    print(f"template source : {src}")
    print(f"template id     : {identifier}")

    if BUILD_DIR.is_dir() and (BUILD_DIR / "build.gradle").is_file() and BUILD_VERSION_FILE.is_file():
        installed = BUILD_VERSION_FILE.read_text(encoding="utf-8").strip()
        if installed == identifier:
            print("already installed with a matching identifier — nothing to do")
            return 0
        print(f"identifier mismatch ({installed!r} != {identifier!r}) — reinstalling")

    if BUILD_DIR.exists():
        shutil.rmtree(BUILD_DIR)
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    BUILD_VERSION_FILE.parent.mkdir(parents=True, exist_ok=True)
    BUILD_VERSION_FILE.write_text(identifier + "\n", encoding="utf-8")

    # .gdignore stops Godot from importing the Gradle tree as project resources.
    (BUILD_DIR / ".gdignore").write_text("", encoding="utf-8")

    written = 0
    with zipfile.ZipFile(src) as zf:
        for info in zf.infolist():
            if info.filename.endswith("/"):
                continue
            target = BUILD_DIR / info.filename
            target.parent.mkdir(parents=True, exist_ok=True)
            with zf.open(info) as srcf, open(target, "wb") as dstf:
                shutil.copyfileobj(srcf, dstf)
            # Preserve the executable bit (gradlew must stay runnable).
            mode = (info.external_attr >> 16) & 0o777
            if mode:
                try:
                    target.chmod(mode)
                except OSError:
                    pass
            written += 1

    if not (BUILD_DIR / "build.gradle").is_file():
        print("::error title=TemplateIncomplete::android_source.zip had no build.gradle",
              file=sys.stderr)
        return 3

    print(f"installed {written} files into {BUILD_DIR.relative_to(ROOT)}")
    print(f".build_version = {identifier}")
    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
