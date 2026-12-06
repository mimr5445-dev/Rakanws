#!/usr/bin/env bash
# Installs the pinned Godot editor binary for headless CI use.
#
# Pinned on purpose: RakanWS targets 4.7.2-stable (ADR-0001). Bumping the engine
# is a decision, not an accident — change GODOT_VERSION here AND in the ADR.
#
# Installs into $HOME/.local/bin (no sudo needed on runners) and appends it to
# $GITHUB_PATH. Emits ::error::/::notice:: annotations so failures are visible in
# the Actions UI *and* through the API even when the raw log host is unreachable.
set -Eeuo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
GODOT_CHANNEL="${GODOT_CHANNEL:-stable}"
DEST_DIR="${DEST_DIR:-$HOME/.local/bin}"
DEST="$DEST_DIR/godot"
ASSET="Godot_v${GODOT_VERSION}-${GODOT_CHANNEL}_linux.x86_64.zip"
TAG="${GODOT_VERSION}-${GODOT_CHANNEL}"
ZIP="/tmp/${ASSET}"

note() { echo "::notice::$*"; }

# 1) Prefer the editor committed in the repository (pinned, offline, identical).
LOCAL_ZIP="$(cd "$(dirname "$0")/../.." && pwd)/_godot/${ASSET}"
if [ -f "$LOCAL_ZIP" ]; then
  note "using the in-repo editor: _godot/${ASSET}"
  ZIP="$LOCAL_ZIP"
  verify_local() {
    local sums
    sums="$(dirname "$LOCAL_ZIP")/SHA256SUMS.txt"
    if [ -f "$sums" ]; then
      if grep -q "${ASSET}" "$sums"; then
        ( cd "$(dirname "$LOCAL_ZIP")" && sha256sum -c --ignore-missing "$sums" ) \
          || { echo "::error::in-repo ${ASSET} failed its SHA256 check"; exit 1; }
        note "in-repo editor checksum verified"
      fi
    else
      note "no _godot/SHA256SUMS.txt — skipping checksum (add one when committing assets)"
    fi
  }
  verify_local
fi
fail() { echo "::error::$*" >&2; exit 1; }

trap 'echo "::error::install_godot.sh failed at line $LINENO (exit $?)"' ERR

echo "Godot ${TAG} -> ${DEST}"
echo "shell: $BASH_VERSION · uname: $(uname -sm) · disk: $(df -h /tmp | tail -1 | awk '{print $4}') free"
echo "tools: curl=$(command -v curl || echo MISSING) unzip=$(command -v unzip || echo MISSING) install=$(command -v install || echo MISSING)"

if [ -f "$ZIP" ] && [ "${ZIP#/tmp/}" != "$ZIP" ] && [ -f "$LOCAL_ZIP" ] && [ "$ZIP" = "$LOCAL_ZIP" ]; then
  note "offline route: no download needed for ${ASSET}"
  SKIP_DOWNLOAD=1
else
  SKIP_DOWNLOAD=0
fi

PRIMARY="https://github.com/godotengine/godot/releases/download/${TAG}/${ASSET}"
echo "probe: $PRIMARY"
if [ "${SKIP_DOWNLOAD}" = "0" ]; then
  PROBE=$(curl -sSL -o /dev/null -w '%{http_code}' --max-time 30 --connect-timeout 15 "$PRIMARY" || echo "curl-error")
  note "primary URL probe -> HTTP ${PROBE}"
fi

download() {
  local url="$1" out="$2"
  echo "download: $url"
  curl -fSL --retry 5 --retry-delay 3 --connect-timeout 20 --max-time 900 -o "$out" "$url" \
    && [ -s "$out" ] && echo "  ok: $(stat -c%s "$out") bytes" \
    && return 0
  echo "  failed (exit $?)" >&2
  return 1
}

if [ "${SKIP_DOWNLOAD}" = "1" ]; then
  note "using the in-repo archive, download skipped"
elif ! download "$PRIMARY" "$ZIP"; then
  note "primary download failed; trying the release-asset API endpoint"
  API="https://api.github.com/repos/godotengine/godot/releases/tags/${TAG}"
  AUTH=()
  [ -n "${GITHUB_TOKEN:-}" ] && AUTH=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  ASSET_ID=$(curl -fsSL --max-time 60 "${AUTH[@]}" -H "Accept: application/vnd.github+json" "$API" \
    | grep -B3 -A3 "\"name\": \"${ASSET}\"" | grep '"id"' | head -1 | tr -dc '0-9' || true)
  if [ -n "$ASSET_ID" ]; then
    note "release asset id ${ASSET_ID}"
    download "https://api.github.com/repos/godotengine/godot/releases/assets/${ASSET_ID}" "$ZIP" \
      -H "Accept: application/octet-stream" || fail "all download routes failed for ${ASSET}"
  else
    fail "could not resolve a release asset id for ${ASSET}"
  fi
fi

rm -rf /tmp/godot_editor && mkdir -p /tmp/godot_editor
unzip -q "$ZIP" -d /tmp/godot_editor || fail "unzip failed on ${ZIP}"

SRC="/tmp/godot_editor/Godot_v${GODOT_VERSION}-${GODOT_CHANNEL}_linux.x86_64"
[ -f "$SRC" ] || fail "binary missing after unzip; contents: $(ls /tmp/godot_editor)"

mkdir -p "$DEST_DIR" || fail "cannot create ${DEST_DIR}"
install -m 0755 "$SRC" "$DEST" || fail "cannot install to ${DEST}"

if [ -n "${GITHUB_PATH:-}" ]; then
  echo "$DEST_DIR" >> "$GITHUB_PATH"
  note "added ${DEST_DIR} to GITHUB_PATH"
fi

VERSION_OUT=$("$DEST" --version 2>&1 || echo "run-failed")
echo "version: ${VERSION_OUT}"
case "$VERSION_OUT" in
  *"${GODOT_VERSION}"*) note "Godot ${GODOT_VERSION} installed and executable" ;;
  *) fail "unexpected godot --version output: ${VERSION_OUT}" ;;
esac
