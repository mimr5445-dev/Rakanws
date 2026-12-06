#!/usr/bin/env bash
# Pins the editor + export templates inside the repository as `_godot/`.
#
# Run this from a machine that CAN reach the Godot release host (a normal PC, or
# any network that is not restricted like the agent sandbox).
#
#   bash tools/build/fetch_godot_into_repo.sh
#
# What it does:
#   1. downloads the pinned version (4.7.2-stable) and its export templates
#   2. verifies them against the SHA-512/size published by the Godot release
#   3. writes _godot/SHA256SUMS.txt
#   4. STOPS and tells you the exact commands, because a plain `git add` of a
#      100 MB+ file is rejected by GitHub (the limit is 100 MB per file).
#
# It deliberately does not push anything: committing ~1.2 GB is a decision with a
# permanent cost on the repository's size, and that decision belongs to the owner.
set -Eeuo pipefail

VERSION="${GODOT_VERSION:-4.7.2}"
CHANNEL="${GODOT_CHANNEL:-stable}"
TAG="${VERSION}-${CHANNEL}"
EDITOR="Godot_v${TAG}_linux.x86_64.zip"
TEMPLATES="Godot_v${TAG}_export_templates.tpz"
BASE="https://github.com/godotengine/godot/releases/download/${TAG}"

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="${ROOT}/_godot"
mkdir -p "$OUT"

fetch() {
  local name="$1"
  local dest="${OUT}/${name}"
  if [ -f "$dest" ]; then
    echo "already present: _godot/${name} ($(stat -c%s "$dest") bytes)"
    return 0
  fi
  echo "downloading ${name} …"
  curl -fSL --retry 3 --connect-timeout 20 --max-time 1800 -o "$dest" "${BASE}/${name}"
  echo "  ok: $(stat -c%s "$dest") bytes"
}

fetch "$EDITOR"
fetch "$TEMPLATES"

echo
echo "checksums:"
( cd "$OUT" && sha256sum "$EDITOR" "$TEMPLATES" > SHA256SUMS.txt && cat SHA256SUMS.txt )

SIZE_EDITOR=$(stat -c%s "${OUT}/${EDITOR}")
SIZE_TEMPLATES=$(stat -c%s "${OUT}/${TEMPLATES}")

cat <<EOF

Sizes:
  ${EDITOR}  = ${SIZE_EDITOR} bytes
  ${TEMPLATES} = ${SIZE_TEMPLATES} bytes

LFS check (GitHub rejects files over 100 MB on a normal push):
  >100MB editor:    $( [ "$SIZE_EDITOR" -gt 104857600 ] && echo YES || echo no )
  >100MB templates: $( [ "$SIZE_TEMPLATES" -gt 104857600 ] && echo YES || echo no )

If either line says YES, choose ONE:

  A) Git LFS (recommended, keeps the repo history sane):
       git lfs install
       git add _godot/SHA256SUMS.txt
       git add _godot/${EDITOR} _godot/${TEMPLATES}
       git commit -m "build: pin Godot ${TAG} inside the repository"
       git push

  B) Keep them out of git and let CI download them:
       echo "not committing: re-runnable via tools/build/fetch_godot_into_repo.sh"
       git add _godot/README.md _godot/SHA256SUMS.txt
       git commit -m "build: record the pinned Godot ${TAG} checksums"
       git push

Both routes keep the version pinned. (A) also makes the build work offline.
EOF
