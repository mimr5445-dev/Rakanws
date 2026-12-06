#!/usr/bin/env python3
"""Fails on `:=` inference from a Variant-returning expression.

GDScript turns the INFERRED_DECLARATION warning into an error in this project's
CI build, so `var x := dict.get("k", null)` does not compile — and because the
breakage is in a *dependency*, the only visible symptom is "Nonexistent function
'new' in base 'GDScript'" somewhere far away (ERROR_LOG ERR-017).

The rule below is deliberately narrow and mechanical: a `:=` declaration is
flagged when its right-hand side is a bare `.get(...)` / `[...]` lookup whose
result type cannot be known statically. Explicit types (`var x: Variant = ...`)
and conversions (`String(...)`, `int(...)`, `_vec3(...)`) are the fix.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]

DECL = re.compile(r"^\s*var\s+([A-Za-z_]\w*)\s*:=\s*(.+)$")
# right-hand sides that are safely typed even though they look like lookups
SAFE_PREFIX = ("String(", "int(", "float(", "bool(", "str(", "Array(", "Vector",
               "\"", "'", "[", "{", "PackedStringArray(")
ALLOW = "variant-inference-ok"


def check_file(path: Path) -> list[str]:
    problems: list[str] = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if ALLOW in raw:
            continue
        m = DECL.match(raw)
        if not m:
            continue
        rhs = m.group(2).strip()
        if rhs.startswith(SAFE_PREFIX) or rhs.startswith("["):
            continue
        # Only a *direct* Dictionary lookup at the head of the expression is
        # statically certain: typed array indexing and typed helper calls are not
        # (and flagging them produces false positives that train people to skip
        # the check).
        if re.match(r"^[A-Za-z_]\w*(\.[A-Za-z_]\w*)*\.get\(", rhs):
            try:
                shown = path.resolve().relative_to(ROOT)
            except ValueError:
                shown = path
            problems.append(
                f"{shown}:{number}: var {m.group(1)} := {rhs}\n"
                f"    -> Variant inference is an error here; annotate the type "
                f"(e.g. var {m.group(1)}: Variant = ...) or convert it."
            )
    return problems


CLASS_DECL = re.compile(r"^class_name\s+(\w+)", re.MULTILINE)


def check_duplicate_class_names(files: list[Path]) -> list[str]:
    """Two scripts declaring the same class_name break the global class registry.

    The failure surfaces far from the cause (a type simply resolves to nothing), so
    it is caught here rather than in Godot.
    """
    seen: dict[str, list[str]] = {}
    for f in files:
        for name in CLASS_DECL.findall(f.read_text(encoding="utf-8")):
            seen.setdefault(name, []).append(str(f.relative_to(ROOT)))
    out: list[str] = []
    for name, owners in seen.items():
        if len(owners) > 1:
            out.append(f"class_name '{name}' declared {len(owners)} times: {', '.join(owners)}")
    return out


def main() -> int:
    files = sorted(ROOT.glob("scripts/**/*.gd")) + sorted(ROOT.glob("tests/**/*.gd")) \
        + sorted(ROOT.glob("tools/**/*.gd"))
    problems: list[str] = []
    for f in files:
        problems.extend(check_file(f))
    problems.extend(check_duplicate_class_names(files))

    print(f"Scanned {len(files)} GDScript files for Variant inference and duplicate class_name")
    for p in problems:
        print(p, file=sys.stderr)
    if problems:
        print(f"\nRESULT: FAIL ({len(problems)} problem(s))", file=sys.stderr)
        return 1
    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
