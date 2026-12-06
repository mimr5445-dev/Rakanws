#!/usr/bin/env bash
# Creates a throwaway Android debug keystore for CI builds.
#
# SECURITY: this key is generated per-run, lives only in the runner's temp dir, and
# is never committed. It is NOT a release key. Release signing material must come
# from repository secrets (see docs/ANDROID_BUILD.md §Release signing) and must
# never be written into the repository.
set -euo pipefail

DEST="${1:-$RUNNER_TEMP/keys/debug.keystore}"
mkdir -p "$(dirname "$DEST")"
rm -f "$DEST"

keytool -genkeypair -v \
  -keystore "$DEST" \
  -storepass android -keypass android \
  -alias androiddebugkey \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -dname "CN=Android Debug,O=Android,C=US" > /dev/null

[ -f "$DEST" ] || { echo "keystore was not created"; exit 1; }
echo "Created ephemeral debug keystore: $DEST"
