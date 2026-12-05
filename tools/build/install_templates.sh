#!/usr/bin/env bash
# Installs the Godot export templates (needed for Android export) for the pinned version.
#
# Templates land in: ~/.local/share/godot/export_templates/<version>.<channel>/
# The Android *source* template (android_source.zip) inside that folder is what
# `--install-android-build-template` copies into the project before a Gradle build.
set -euo pipefail

GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
GODOT_CHANNEL="${GODOT_CHANNEL:-stable}"
TEMPLATE_DIR="${HOME}/.local/share/godot/export_templates"
VERSION_DIR="${TEMPLATE_DIR}/${GODOT_VERSION}.${GODOT_CHANNEL}"

if [ -f "${VERSION_DIR}/android_source.zip" ] || [ -f "${VERSION_DIR}/android_debug.apk" ]; then
  echo "Templates already present in ${VERSION_DIR}"
  ls -1 "${VERSION_DIR}" | head -5
  exit 0
fi

URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-${GODOT_CHANNEL}/Godot_v${GODOT_VERSION}-${GODOT_CHANNEL}_export_templates.tpz"
echo "Downloading export templates ${GODOT_VERSION}-${GODOT_CHANNEL}"
curl -fsSL --retry 5 --retry-delay 3 --connect-timeout 30 -o /tmp/templates.tpz "$URL"

rm -rf /tmp/tpl && mkdir -p /tmp/tpl
unzip -q /tmp/templates.tpz -d /tmp/tpl
mkdir -p "$TEMPLATE_DIR"
rm -rf "$VERSION_DIR"
mv /tmp/tpl/templates "$VERSION_DIR"

echo "Installed templates into ${VERSION_DIR}"
ls -1 "$VERSION_DIR" | grep -i android | head -10
