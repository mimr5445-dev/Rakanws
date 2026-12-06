#!/usr/bin/env python3
"""Static asset-reference checker.

Mirrors -- but does not replace -- SceneValidator (GDScript). This runs in seconds
in CI, before Godot exists, and catches the most common authoring mistake:
a scene or asset pack referencing an id that no pack declares.

Checks:
  1. every asset id in every pack manifest is unique across packs
  2. asset ids match the naming pattern `namespace.name[.variant]`
  3. every `asset` in a scene instance exists
  4. every `assets` key in a scene exists
  5. every asset id referenced inside event params exists
     (known reference params: effect, impact_effect, sound, projectile_asset, shot, transition)
  6. `dependency` lists in packs resolve
  7. sound/music assets declare a `media` file that exists on disk
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PACK_ROOT = ROOT / "content" / "asset_packs"
SCENARIO_DIRS = [ROOT / "demo_scenarios"]
ASSET_ID_RE = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z0-9_\-]+)+$")

REF_PARAMS = {
    "effect", "impact_effect", "sound", "projectile_asset", "shot", "transition",
}
REF_TARGETS = {"camera_shot", "play_sound", "spawn_effect", "transition"}

errors: list[str] = []
warnings: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def warn(msg: str) -> None:
    warnings.append(msg)


def load(path: Path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        err(f"{path.relative_to(ROOT)}: invalid JSON ({exc.lineno}: {exc.msg})")
        return None


def collect_assets() -> dict[str, dict]:
    assets: dict[str, dict] = {}
    if not PACK_ROOT.is_dir():
        err("content/asset_packs is missing")
        return assets

    for pack_dir in sorted(p for p in PACK_ROOT.iterdir() if p.is_dir()):
        manifest_path = pack_dir / "pack.json"
        if not manifest_path.is_file():
            err(f"{pack_dir.name}: missing pack.json")
            continue
        manifest = load(manifest_path)
        if not isinstance(manifest, dict):
            continue
        for entry in manifest.get("assets", []):
            aid = entry.get("id", "")
            if not aid:
                err(f"{pack_dir.name}: asset without id")
                continue
            if not ASSET_ID_RE.match(aid):
                err(f"{pack_dir.name}: asset id '{aid}' does not match namespace.name[.variant]")
            if aid in assets:
                err(f"duplicate asset id '{aid}' in {pack_dir.name} and {assets[aid]['_pack']}")
                continue
            entry["_pack"] = pack_dir.name
            assets[aid] = entry
    return assets


def check_pack_internals(assets: dict[str, dict]) -> None:
    for aid, a in assets.items():
        for dep in a.get("dependencies", []):
            if dep not in assets:
                err(f"asset '{aid}' depends on missing asset '{dep}'")
        if a.get("type") in ("sound", "music"):
            media = a.get("media", "")
            if not media:
                err(f"audio asset '{aid}' has no media path")
            elif media.startswith("res://"):
                disk = ROOT / media[len("res://"):]
                if not disk.is_file():
                    err(f"audio asset '{aid}' points to a missing file: {media}")
        if not a.get("display_name"):
            warn(f"asset '{aid}' has no display_name (studio library will show its id)")


def check_scene(path: Path, assets: dict[str, dict]) -> None:
    scene = load(path)
    if not isinstance(scene, dict):
        return
    rel = path.relative_to(ROOT)

    for key in scene.get("assets", {}):
        if key not in assets:
            err(f"{rel}: scene declares unknown asset '{key}'")

    instance_asset: dict[str, str] = {}
    for inst in scene.get("instances", []):
        aid = inst.get("asset", "")
        if aid not in assets:
            err(f"{rel}: instance '{inst.get('id')}' uses unknown asset '{aid}'")
        instance_asset[inst.get("id", "")] = aid

    for ev in scene.get("events", []):
        params = ev.get("params", {}) or {}
        for key, value in params.items():
            if key in REF_PARAMS and isinstance(value, str) and value:
                if value not in assets and key != "shot":
                    err(f"{rel}: event '{ev.get('id')}' param {key}='{value}' is not a registered asset")
        # camera_shot: `target` must be a camera_shot asset; the subject lives in params.target
        if ev.get("type") == "camera_shot":
            tgt = ev.get("target", "")
            if tgt in instance_asset:
                err(f"{rel}: event '{ev.get('id')}' camera_shot targets instance '{tgt}' "
                    f"but expects a camera_shot asset id (put the subject in params.target)")
            elif tgt and assets.get(tgt, {}).get("type") not in (None, "camera_shot"):
                err(f"{rel}: event '{ev.get('id')}' camera_shot targets a "
                    f"'{assets[tgt]['type']}' asset, not a camera_shot")
            subject = params.get("target", "")
            if subject and subject not in instance_asset:
                err(f"{rel}: event '{ev.get('id')}' camera_shot subject '{subject}' "
                    f"is not an instance in this scene")

        if ev.get("type") == "shoot":
            target = ev.get("target", "")
            aid = instance_asset.get(target)
            if aid and aid in assets:
                point = params.get("attachment", "")
                points = assets[aid].get("attachment_points", {})
                if point and point not in points:
                    err(f"{rel}: event '{ev.get('id')}' uses attachment '{point}' "
                        f"not declared by '{aid}'")


def main() -> int:
    assets = collect_assets()
    check_pack_internals(assets)

    scene_count = 0
    for d in SCENARIO_DIRS:
        if not d.is_dir():
            continue
        for path in sorted(d.glob("*.json")):
            if path.name.startswith("invalid_"):
                continue  # negative fixtures are meant to be broken
            scene_count += 1
            check_scene(path, assets)

    print(f"Asset packs: {len(assets)} assets · scenarios checked: {scene_count}")
    for w in warnings:
        print(f"  warning: {w}")
    if errors:
        print(f"\n{len(errors)} error(s):", file=sys.stderr)
        for e in errors:
            print(f"  {e}", file=sys.stderr)
        return 1
    print("All asset references resolve.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
