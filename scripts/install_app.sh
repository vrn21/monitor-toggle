#!/usr/bin/env bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="MonitorToggle.app"
DIST_APP="$ROOT_DIR/dist/$APP_NAME"
TARGET_APP="/Applications/$APP_NAME"

if [[ ! -d "$DIST_APP" ]]; then
  echo "Packaged app not found. Running package script first..."
  "$ROOT_DIR/scripts/package_app.sh"
fi

echo "Installing to $TARGET_APP ..."
rm -rf "$TARGET_APP"
ditto "$DIST_APP" "$TARGET_APP"

echo "Installed."
echo "Launching app..."
open "$TARGET_APP"
