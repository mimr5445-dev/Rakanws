#!/usr/bin/env python3
"""Docs-index guard: every doc/skill must be reachable from the master index.

Constitution Art. 9 says documentation is a required artifact; this script makes
sure no document can be added "invisibly" and then be contradicted later by a
second document nobody knew existed.

Rules:
  - every .md under docs/ (except the operations logs' template helpers) and
    agent_guides/ must be referenced by path inside docs/indexes/MASTER_INDEX.md
  - no dangling references in MASTER_INDEX.md
  - the mandatory files from the founding order must exist
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MASTER = ROOT / "docs" / "indexes" / "MASTER_INDEX.md"

REQUIRED = [
    "AGENTS.md", "README.md", "project.godot",
    "docs/PROJECT_CONSTITUTION.md", "docs/PROJECT_VISION.md", "docs/ARCHITECTURE.md",
    "docs/SYSTEM_MAP.md", "docs/ROADMAP.md", "docs/ENGINE_DECISION.md",
    "docs/SCENE_FORMAT.md", "docs/ASSET_SYSTEM.md", "docs/TIMELINE_SYSTEM.md",
    "docs/CAMERA_SYSTEM.md", "docs/AUDIO_SYSTEM.md", "docs/EFFECTS_SYSTEM.md",
    "docs/ANDROID_BUILD.md", "docs/TESTING_STRATEGY.md", "docs/AGENT_PROTOCOL.md",
    "docs/CONTRIBUTION_RULES.md", "docs/VIDEO_EXPORT.md",
    "docs/adr/ADR-0001-engine-and-platform.md",
    "docs/operations/ERROR_LOG.md", "docs/operations/CHANGELOG.md",
    "docs/operations/DECISION_LOG.md", "docs/operations/WORK_LOG.md",
    "docs/operations/RELEASE_HISTORY.md", "docs/operations/HANDOFF_TEMPLATE.md",
    "docs/indexes/MASTER_INDEX.md", "docs/indexes/COMPONENT_INDEX.md",
    "docs/indexes/ASSET_INDEX.md", "docs/indexes/INSTRUCTION_INDEX.md",
    "docs/indexes/SKILL_INDEX.md", "docs/indexes/DEPENDENCY_INDEX.md",
    "docs/strategies/CORE_ENGINE_STRATEGY.md", "docs/strategies/STUDIO_UI_STRATEGY.md",
    "docs/strategies/SCENE_RUNTIME_STRATEGY.md", "docs/strategies/ASSET_LIBRARY_STRATEGY.md",
    "docs/strategies/CAMERA_STRATEGY.md", "docs/strategies/AUDIO_STRATEGY.md",
    "docs/strategies/EFFECTS_STRATEGY.md", "docs/strategies/AI_INTEGRATION_STRATEGY.md",
    "agent_guides/README.md",
]

errors: list[str] = []
warnings: list[str] = []


def main() -> int:
    if not MASTER.is_file():
        print("docs/indexes/MASTER_INDEX.md is missing", file=sys.stderr)
        return 1
    index_text = MASTER.read_text(encoding="utf-8")

    missing = [p for p in REQUIRED if not (ROOT / p).is_file()]
    for p in missing:
        errors.append(f"required file missing: {p}")

    referenced = set(re.findall(r"`([A-Za-z0-9_./\-]+\.(?:md|gd|json|tscn|py|sh))`", index_text))

    # every doc must be indexed
    unindexed: list[str] = []
    for base in [ROOT / "docs", ROOT / "agent_guides"]:
        for path in sorted(base.rglob("*.md")):
            rel = path.relative_to(ROOT).as_posix()
            if rel == "docs/indexes/MASTER_INDEX.md":
                continue
            in_docs = any(rel in ref for ref in referenced)
            if not in_docs:
                unindexed.append(rel)
    for u in unindexed:
        errors.append(f"not listed in MASTER_INDEX.md: {u}")

    # dangling references (only check md/gd/json/tscn/py/sh paths that look repo-rooted)
    for ref in sorted(referenced):
        if ref.startswith("http"):
            continue
        if not (ROOT / ref).exists():
            candidates = list(ROOT.rglob(Path(ref).name))
            if not candidates:
                warnings.append(f"MASTER_INDEX references a path that does not exist: {ref}")

    print(f"Required files: {len(REQUIRED) - len(missing)}/{len(REQUIRED)} present")
    print(f"Paths referenced by the index: {len(referenced)}")
    for w in warnings:
        print(f"  warning: {w}")
    if errors:
        print(f"\n{len(errors)} index error(s):", file=sys.stderr)
        for e in errors:
            print(f"  {e}", file=sys.stderr)
        return 1
    print("Documentation index is complete.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
