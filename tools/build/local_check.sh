#!/usr/bin/env bash
# Runs every check that does NOT need Godot, in one command.
#
# Use it before pushing from anywhere (phone CI is not a substitute for a local
# check when you have a terminal), and use it in CI so the set never diverges.
#
#   bash tools/build/local_check.sh
#
# Exit code 0 means: every static gate passed. It says nothing about the GDScript
# test suite, which needs the engine (see docs/TESTING_STRATEGY.md).
set -Eeuo pipefail

cd "$(dirname "$0")/../.."

fail=0
run() {
  local label="$1"; shift
  printf '%-46s' "$label"
  if output=$("$@" 2>&1); then
    echo "PASS"
  else
    echo "FAIL"
    echo "$output" | tail -20 | sed 's/^/    /'
    fail=1
  fi
}

PY=python3
run "JSON / schema well-formedness"   $PY tools/validators/validate_json.py
run "asset references resolve"        $PY tools/validators/check_asset_refs.py
run "event contract agreement"        $PY tools/validators/check_contracts.py
run "documentation index complete"    $PY tools/validators/check_docs_index.py
run "no Variant inference"            $PY tools/validators/check_gdscript_variant.py
run "CI-required files committed"     $PY tools/validators/check_build_scripts.py
run "workflow YAML valid"             $PY tools/validators/check_workflows.py
run "Android plugin source/metadata"   $PY tools/validators/check_android_plugin.py

echo
if [ "$fail" -eq 0 ]; then
  echo "All static checks passed."
  echo "Not covered here: the GDScript suite and the APK build — both run in CI."
else
  echo "Some checks failed. CI would fail too; fix before pushing."
fi
exit "$fail"
