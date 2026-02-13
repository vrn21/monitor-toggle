# Phase 01 Research: Deep UX and Raycast Integration

Date: 2026-02-13  
Scope: Define the best user experience for a macOS M1 external-display toggle utility, including optional Raycast support.

## UX objective

Minimize downtime friction when the external monitor loses power but remains logically attached through a dongle.

Success means:

1. User can recover to internal-only mode in one action.
2. User can restore extended mode in one action.
3. User can always see current mode quickly.
4. Actions are fast, predictable, and reversible.

## Grounded UX constraints

1. Menu bar space is limited; status items can be hidden by the system/user.
2. A menu bar extra should expose concise, high-value actions.
3. Display topology can change across reconnect events; display identifiers may shift depending on hardware paths.
4. Some external-display hardware combinations (especially adapter paths) have control limitations; UX should not depend on DDC power features.

## Benchmark patterns from adjacent tools

1. MonitorControl focuses on lightweight menu-bar-first control and hotkeys, which validates low-friction quick interaction as a successful pattern.
2. Displayplacer workflows are command-centric and deterministic, which validates profile-based switching over heuristic runtime display detection.
3. Raycast already hosts a displayplacer extension, which validates keyboard-first display mode workflows as a real user behavior pattern.

## UX scenarios to support

1. Power outage happened while working on external: user clicks one menu action to move all windows back to internal.
2. External power is back: user restores prior extended layout in one action.
3. Display identity changed after reconnect: user re-detects and refreshes profiles without manually editing command strings.
4. User is keyboard-first: triggers toggle from Raycast hotkey without opening menu bar.

## Proposed UX model (recommended)

Primary interaction: native menu bar utility.

Menu content:

- `Toggle Display Mode` (default action)
- `Switch to Internal Only`
- `Restore Extended`
- separator
- `Auto-restore when external returns` (toggle)
- `Open Logs`
- `Quit`

Status representation:

- Icon-only by default (space efficient).
- Optional short label mode (`ON`, `OFF`) for clarity.
- Tooltip includes current applied profile + last action timestamp.

Failure handling:

- If a profile apply fails, keep previous mode state and show actionable error: "External profile not found. Re-detect displays."
- Include a one-click `Re-detect and rebuild profiles`.

## Raycast UX options

### Option A (recommended): Raycast extension as command surface over the native app

Commands:

- `Toggle External Display`
- `Set Internal Only`
- `Restore Extended`
- `Show Display Mode Status`

Implementation concept:

- Raycast command triggers app via custom URL scheme or lightweight CLI bridge.
- Native app remains source of truth for profiles and state.

Why this is best:

- Keeps display logic in one place.
- Enables keyboard-first workflows via Raycast hotkeys.
- Avoids duplicate profile/config logic inside extension.

Raycast command type guidance:

- Use `no-view` commands for `Toggle`, `Internal Only`, `Restore Extended` (fast execution, minimal UI).
- Use one lightweight `view` command only for status + troubleshooting details if needed.

### Option B: Raycast-only solution

Not recommended for this use case. It introduces state-management complexity and makes ongoing background status/state handling harder than a native menu bar app.

## Inferences (explicit)

1. Inference: one-click mode switching is the highest-value UX because your failure mode is urgent and repetitive.
2. Inference: robust fallback actions ("re-detect", "restore previous") matter more than visual polish for MVP quality.
3. Inference: optional Raycast commands improve speed for advanced users without replacing the menu bar app.

## Industry-standard UX decisions for MVP

1. Keep the app agent-style (menu bar only, no Dock icon) for low clutter.
2. Keep primary action in one click; avoid modal workflows.
3. Preserve and restore known-good display profiles instead of recomputing layout every toggle.
4. Offer explicit deterministic commands in addition to generic toggle.
5. Add global hotkey later if Raycast is not present.
6. Keep a deterministic "safe mode" action (`Internal Only`) always visible.

## UX acceptance criteria (research output)

1. Time-to-recover target: user can execute `Internal Only` in under 2 seconds from menu bar.
2. Zero-guessing labels: no ambiguous text like `Switch`; use concrete outcomes (`Restore Extended`).
3. Mode visibility: current mode shown in menu title/icon state and reflected in Raycast status command.
4. Error recovery: any failed apply offers a one-action `Re-detect and rebuild profiles`.
5. Reversibility: every mode-changing command has a clear inverse command.

## Source-backed notes

1. Apple menu/status APIs and UX patterns support concise menu-bar-first interactions and agent-style apps.
2. Raycast commands are well-suited for no-view quick actions and can open URLs/execute bridge commands.
3. Raycast menu bar commands can be hidden when menu bar space is constrained; they should be optional, not the only control surface.
4. Existing display-control tooling demonstrates practical behavior limits and identifier variability across setups.

## Sources

Apple:

- [SwiftUI `MenuBarExtra`](https://developer.apple.com/documentation/swiftui/menubarextra)
- [AppKit `NSStatusBar`](https://developer.apple.com/documentation/appkit/nsstatusbar?language=objc)
- [Human Interface Guidelines: Menus](https://developer.apple.com/design/human-interface-guidelines/menus)
- [Launch Services Keys (`LSUIElement`)](https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/LaunchServicesKeys.html)

Raycast:

- [Raycast API: Introduction](https://developers.raycast.com/api-reference)
- [Raycast API: Manifest](https://developers.raycast.com/information/lifecycle/manifest)
- [Raycast API: Utilities](https://developers.raycast.com/api-reference/utilities)
- [Raycast Script Commands](https://developers.raycast.com/information/lifecycle/script-commands)
- [Raycast extension docs repo](https://github.com/raycast/extensions)
- [Displayplacer extension in Raycast Store](https://www.raycast.com/lau1944/displayplacer)

Display tooling and behavior references:

- [displayplacer](https://github.com/jakehilborn/displayplacer)
- [MonitorControl](https://github.com/MonitorControl/MonitorControl)

Evidence examples:

- [MonitorControl README limitations](https://github.com/MonitorControl/MonitorControl#limitations)
- [Raycast manifest: command modes](https://developers.raycast.com/information/lifecycle/manifest)
- [Raycast utilities (`open`, process helpers)](https://developers.raycast.com/api-reference/utilities)
