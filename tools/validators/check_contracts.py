#!/usr/bin/env python3
"""Contract-drift guard.

Three places describe the same reality:
  1. scripts/core/event_system/event_schema.gd   (executable truth)
  2. schemas/scenarios/scene.schema.json         (external contract)
  3. docs/SCENE_FORMAT.md                        (human contract)

This script fails the build when they disagree, which is the only reliable way to
stop a future agent from silently inventing a fourth version (Constitution Art. 4).
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA = ROOT / "schemas" / "scenarios" / "scene.schema.json"
EVENT_SCHEMA_GD = ROOT / "scripts" / "core" / "event_system" / "event_schema.gd"
VERSION_GD = ROOT / "scripts" / "core" / "version.gd"
DOC = ROOT / "docs" / "SCENE_FORMAT.md"

errors: list[str] = []


def gd_event_types() -> set[str]:
    text = EVENT_SCHEMA_GD.read_text(encoding="utf-8")
    body = text.split("const TYPES := {", 1)[1]
    # top-level keys look like:  \t"type_name": {
    return set(re.findall(r'^\t"([a-z_]+)":\s*\{', body, flags=re.MULTILINE))


def gd_const(path: Path, name: str) -> str | None:
    m = re.search(rf'const {name} := "([^"]+)"', path.read_text(encoding="utf-8"))
    return m.group(1) if m else None


def schema_event_types() -> set[str]:
    data = json.loads(SCHEMA.read_text(encoding="utf-8"))
    node = data["$defs"]["event"]["properties"]["type"]
    return {opt["const"] for opt in node["oneOf"]}


def documented_event_types() -> set[str]:
    if not DOC.is_file():
        errors.append("docs/SCENE_FORMAT.md is missing")
        return set()
    text = DOC.read_text(encoding="utf-8")
    # Only the event-type table counts: between the section heading and the
    # next "###" subsection. Other tables in the doc are field lists, not commands.
    marker = "## 4. جدول الأوامر"
    if marker not in text:
        return set()
    section = text.split(marker, 1)[1]
    section = section.split("###", 1)[0]
    return set(re.findall(r"^\|\s*`([a-z_]+)`\s*\|", section, flags=re.MULTILINE))


def main() -> int:
    code = gd_event_types()
    schema = schema_event_types()
    docs = documented_event_types()

    if not code:
        errors.append("could not parse EventSchema.TYPES from event_schema.gd")
    if not schema:
        errors.append("could not parse event types from scene.schema.json")
    if not docs:
        errors.append("docs/SCENE_FORMAT.md has no event table (expected '| `type` |' rows)")

    for name, a, b in [
        ("event_schema.gd", code, schema),
        ("scene.schema.json", schema, code),
        ("docs/SCENE_FORMAT.md", docs, code),
    ]:
        missing = b - a
        extra = a - b
        if missing:
            errors.append(f"{name} is missing event type(s): {', '.join(sorted(missing))}")
        if extra:
            errors.append(f"{name} declares unknown event type(s): {', '.join(sorted(extra))}")

    # version constants must agree with the schema's own description
    schema_version = gd_const(VERSION_GD, "SCENE_SCHEMA_VERSION")
    if schema_version is None:
        errors.append("RakanVersion.SCENE_SCHEMA_VERSION not found")
    else:
        schema_data = json.loads(SCHEMA.read_text(encoding="utf-8"))
        schema_id = schema_data.get("$id", "")
        if f"scene-{schema_version}.json" not in schema_id:
            errors.append(
                f"scene.schema.json $id ('{schema_id}') does not match "
                f"RakanVersion.SCENE_SCHEMA_VERSION ({schema_version})"
            )

    app_version = gd_const(VERSION_GD, "APP_VERSION")
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
    if app_version and f'config/version="{app_version}"' not in project:
        errors.append(f"project.godot version does not match APP_VERSION ({app_version})")

    print(f"Event types — code: {len(code)}, schema: {len(schema)}, docs: {len(docs)}")
    print(f"Scene schema version: {schema_version} · App version: {app_version}")

    if errors:
        print(f"\n{len(errors)} contract error(s):", file=sys.stderr)
        for e in errors:
            print(f"  {e}", file=sys.stderr)
        return 1
    print("Contracts agree.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
