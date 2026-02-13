<p align="center">
  <img src="assets/branding/banner.svg" alt="DockSentry banner" width="100%" />
</p>

<h1 align="center">DockSentry</h1>
<p align="center"><strong>Recover your Mac workspace instantly when external monitor power drops.</strong></p>
<p align="center">Source project name in code: <code>MonitorToggleApp</code></p>

<p align="center">
  <a href="assets/demo/navbar-demo.mp4">Watch Demo Video</a>
</p>

<p align="center">
  <video src="assets/demo/navbar-demo.mp4" controls width="920"></video>
</p>
<p align="center"><sub>If inline playback is not supported in your viewer, use the demo link above.</sub></p>

## What it solves

When your external monitor loses power but remains logically attached via dongle/HDMI, macOS can keep treating it as active extended space.

DockSentry gives you a reliable menu bar control to:

- switch to `Internal Only` immediately
- restore `Extended` when power returns
- optionally auto-restore after reconnect

## Why DockSentry

- Fast: one-click recovery from the menu bar.
- Practical: built for unstable external power chains.
- Recoverable: failed apply -> rebuild profiles -> retry once.
- Scriptable: same engine exposed through headless actions and Raycast scripts.

## Quick start

### 1) Install dependency

```bash
brew install displayplacer
```

### 2) Build and package app

```bash
xcrun swift build -c release
./scripts/package_app.sh
```

### 3) Install to Applications and launch

```bash
./scripts/install_app.sh
```

After launch, the app runs as a menu bar utility in the background (no terminal required).
Use `Quit` in the app menu to fully stop it.

## Core workflow

1. Click DockSentry in the menu bar.
2. Use `Switch to Internal Only` during monitor power loss.
3. Use `Restore Extended` when external display power is back.
4. Optional: enable `Auto-restore when external returns`.
5. Optional: enable `Launch at login` from the same menu.

## Raycast integration

Script commands are included in `raycast/`:

- `raycast/monitor-toggle-toggle.sh`
- `raycast/monitor-toggle-internal-only.sh`
- `raycast/monitor-toggle-restore-extended.sh`
- `raycast/monitor-toggle-status.sh`

All commands call the same core runtime actions.

## Headless actions

```bash
./.build/release/monitor-toggle-app --action status
./.build/release/monitor-toggle-app --action toggle
./.build/release/monitor-toggle-app --action internal-only
./.build/release/monitor-toggle-app --action restore-extended
./.build/release/monitor-toggle-app --action rebuild
```

## Paths

- Config: `~/Library/Application Support/MonitorToggleApp/config.json`
- Logs: `~/Library/Application Support/MonitorToggleApp/logs/app.log`

## Troubleshooting

- If restore fails, run `Re-detect and rebuild profiles` from the menu.
- If external was previously removed from topology, reconnect dongle/cable once, then rebuild profiles.
- If dependency is missing, install with `brew install displayplacer`.

## Security note (current distribution model)

Current packaging is ad-hoc signed for local/dev distribution. For broad consumer distribution, add Developer ID signing + notarization and dependency integrity pinning.

## Media generation

Regenerate demo video:

```bash
xcrun swift ./scripts/generate_demo_video.swift
```
