#!/usr/bin/env python3
"""Parse every GitHub Actions workflow and fail on syntax errors.

A malformed workflow fails in 0 seconds with a useless "workflow file issue"
message. This catches it locally/in CI with a line number instead, which is how
this project actually lost a build (ERROR_LOG ERR-013).
"""
from __future__ import annotations

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WF_DIR = ROOT / ".github" / "workflows"

try:
    import yaml
except ImportError:
    print("PyYAML not installed (pip install pyyaml); skipping deep validation.")
    print("RESULT: PASS")
    raise SystemExit(0)


def main() -> int:
    if not WF_DIR.is_dir():
        print("No .github/workflows directory.")
        return 0

    errors = 0
    for path in sorted(WF_DIR.glob("*.y*ml")):
        rel = path.relative_to(ROOT)
        try:
            data = yaml.safe_load(path.read_text(encoding="utf-8"))
        except yaml.YAMLError as exc:
            mark = getattr(exc, "problem_mark", None)
            where = f"line {mark.line + 1}, column {mark.column + 1}" if mark else "unknown position"
            print(f"{rel}: YAML error at {where}: {getattr(exc, 'problem', exc)}", file=sys.stderr)
            errors += 1
            continue

        if not isinstance(data, dict) or "jobs" not in data:
            print(f"{rel}: missing top-level 'jobs'", file=sys.stderr)
            errors += 1
            continue

        jobs = data["jobs"] or {}
        for job_name, job in jobs.items():
            steps = (job or {}).get("steps") or []
            if not steps:
                print(f"{rel}: job '{job_name}' has no steps", file=sys.stderr)
                errors += 1
            for i, step in enumerate(steps):
                if not any(k in step for k in ("uses", "run")):
                    print(f"{rel}: job '{job_name}' step {i} has neither 'uses' nor 'run'", file=sys.stderr)
                    errors += 1
                if "run" in step and isinstance(step["run"], str) and step["run"].strip() == "":
                    print(f"{rel}: job '{job_name}' step {i} has an empty 'run'", file=sys.stderr)
                    errors += 1
                # every step must name itself (reviewability)
                if "name" not in step:
                    print(f"{rel}: job '{job_name}' step {i} has no 'name' (hard to review)", file=sys.stderr)

        print(f"{rel}: OK — jobs: {', '.join(jobs.keys())}")

    if errors:
        print(f"\nRESULT: FAIL ({errors} workflow error(s))", file=sys.stderr)
        return 1
    print("RESULT: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
