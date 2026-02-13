#!/usr/bin/env bash

# Required parameters:
# @raycast.schemaVersion 1
# @raycast.title Monitor Restore Extended
# @raycast.mode compact
# @raycast.packageName Monitor Toggle

# Optional parameters:
# @raycast.icon desktop

set -euo pipefail

BIN_PATH="${MONITOR_TOGGLE_BIN:-/Users/vrn21/Developer/monitor-toggle-app/.build/release/monitor-toggle-app}"

if [[ ! -x "$BIN_PATH" ]]; then
  echo "Binary not found or not executable: $BIN_PATH"
  echo "Build first with: xcrun swift build -c release"
  exit 1
fi

"$BIN_PATH" --action restore-extended
