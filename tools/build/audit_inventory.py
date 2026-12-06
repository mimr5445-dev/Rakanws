#!/usr/bin/env python3
"""Prints the live inventory of the repository: what exists, who owns it, what is tested.

Why this exists: the audit must come from the tree itself, not from memory or from
the previous agent's report (AGENTS.md forbids relying on chat history). Run it
whenever a claim about "what we have" needs to be checked.

Exit code is always 0: this tool reports, the validators enforce.
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

MODULES = {
    "core/asset_registry": "scripts/core/asset_registry",
    "core/scene_document": "scripts/core/scene_document",
    "core/scene_runtime": "scripts/core/scene_runtime",
    "core/timeline": "scripts/core/timeline",
    "core/validation": "scripts/core/validation",
    "core/camera": "scripts/core/camera",
    "core/audio": "scripts/core/audio",
    "core/effects": "scripts/core/effects",
    "core/event_system": "scripts/core/event_system",
    "studio/ui": "scripts/studio",
    "app": "scripts/app",
    "build": "tools/build",
    "validators": "tools/validators",
    "tests": "tests",
}


def count_lines(paths: list[Path]) -> int:
    total = 0
    for p in paths:
        try:
            total += len(p.read_text(encoding="utf-8").splitlines())
        except (OSError, UnicodeDecodeError):
            pass
    return total


def git(*args: str) -> str:
    try:
        return subprocess.run(
            ["git", *args], cwd=ROOT, capture_output=True, text=True, check=False
        ).stdout.strip()
    except OSError:
        return ""


def count_tests() -> tuple[int, int]:
    """Counts test files and executed test cases.

    A case is `func test_<name>(...)` whose body is not commented out. The regex
    tolerates wrapped signatures, which a plain `count("\\nfunc test_")` misses.
    """
    tests = sorted((ROOT / "tests").rglob("test_*.gd"))
    cases = 0
    pattern = re.compile(r"^func test_\w+\s*\(", re.MULTILINE)
    for t in tests:
        cases += len(pattern.findall(t.read_text(encoding="utf-8")))
    return len(tests), cases


def main() -> int:
    print("=" * 62)
    print("RakanWS inventory")
    print("=" * 62)
    print(f"branch : {git('rev-parse', '--abbrev-ref', 'HEAD')}")
    print(f"commit : {git('rev-parse', 'HEAD')}")
    print(f"commits: {git('rev-list', '--count', 'HEAD')}")
    print()

    print(f"{'module':<26}{'files':>6}{'lines':>8}")
    print("-" * 40)
    grand = 0
    for name, rel in MODULES.items():
        base = ROOT / rel
        if name == "validators":
            files = sorted(base.glob("*.py")) if base.exists() else []
        elif name == "build":
            files = sorted(base.glob("*.sh")) + sorted(base.glob("*.gd")) + sorted(base.glob("*.py")) \
                if base.exists() else []
        else:
            files = sorted(base.rglob("*.gd")) if base.exists() else []
        n = count_lines(files)
        grand += n
        print(f"{name:<26}{len(files):>6}{n:>8}")
    print("-" * 40)
    print(f"{'total':<26}{'':>6}{grand:>8}")
    print()

    test_files, cases = count_tests()
    print(f"test files : {test_files}")
    print(f"test cases : {cases}")
    print(f"godot suite: {'87 (last CI run 47692897947)' if cases == 87 else 'CHECK — differs from the last CI run'}")

    packs = sorted((ROOT / "content" / "asset_packs").glob("*/pack.json"))
    assets = 0
    for pack in packs:
        try:
            data = json.loads(pack.read_text(encoding="utf-8"))
            assets += len(data.get("assets", []))
        except (OSError, json.JSONDecodeError):
            pass
    print(f"asset packs: {len(packs)}   assets: {assets}")

    scenes = sorted(p.name for p in (ROOT / "demo_scenarios").glob("*.json"))
    print(f"scenarios  : {len(scenes)} -> {', '.join(scenes)}")

    validators = sorted((ROOT / "tools" / "validators").glob("*.py"))
    print(f"validators : {len(validators)}")
    for v in validators:
        print(f"             - {v.name}")

    docs = sorted((ROOT / "docs").rglob("*.md"))
    print(f"docs       : {len(docs)} markdown files")
    print("=" * 62)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
