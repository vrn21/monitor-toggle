# Raycast Script Commands

These scripts call the app's headless command mode:

- `monitor-toggle-app --action toggle`
- `monitor-toggle-app --action internal-only`
- `monitor-toggle-app --action restore-extended`
- `monitor-toggle-app --action status`

## Setup

1. Build the app in release mode:
   - `xcrun swift build -c release`
2. Set `MONITOR_TOGGLE_BIN` to the binary path, for example:
   - `/Users/vrn21/Developer/monitor-toggle-app/.build/release/monitor-toggle-app`
3. Import scripts from this directory into Raycast Script Commands.

If `MONITOR_TOGGLE_BIN` is not set, scripts default to:

- `/Users/vrn21/Developer/monitor-toggle-app/.build/release/monitor-toggle-app`
