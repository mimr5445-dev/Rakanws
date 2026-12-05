#!/usr/bin/env python3
"""Validate that every JSON file in the repository parses and is an object/array.

Runs in CI *before* Godot is downloaded, so a typo in a scenario or asset pack
fails in ~5 seconds instead of after a multi-minute engine install.

Exit code 0 = all good, 1 = at least one file is broken.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SKIP_DIRS = {".git", ".godot", "build", "node_modules", "__pycache__", "tools"}
SCAN_DIRS = ["schemas", "content", "demo_scenarios", "docs", "tests"]


def main() -> int:
    broken: list[tuple[Path, str]] = []
    checked = 0

    paths: list[Path] = []
    for d in SCAN_DIRS:
        base = ROOT / d
        if base.is_dir():
            paths.extend(base.rglob("*.json"))

    for path in sorted(p for p in paths if p.is_file()):
        if any(part in SKIP_DIRS for part in path.relative_to(ROOT).parts):
            continue
        checked += 1
        try:
            data = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            broken.append((path, f"line {exc.lineno}: {exc.msg}"))
            continue
        if not isinstance(data, (dict, list)):
            broken.append((path, "top-level JSON must be an object or array"))

    print(f"JSON files checked: {checked}")
    if broken:
        print(f"\n{len(broken)} broken JSON file(s):", file=sys.stderr)
        for path, reason in broken:
            print(f"  {path.relative_to(ROOT)}: {reason}", file=sys.stderr)
        return 1
    print("All JSON files parse.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
