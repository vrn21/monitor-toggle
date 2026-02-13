# Phase 01 Research: Implementation Deep Dive

Date: 2026-02-13  
Scope: Deep technical research for "how to implement" the monitor-toggle utility on Apple Silicon macOS.

## Problem restatement

When external monitor power fails, the adapter remains connected and macOS may keep an extended desktop active on a non-visible screen. We need a fast, reliable way to force an internal-only workspace and restore extended mode later.

## Key implementation question

Which architecture gives the highest reliability and lowest build risk for an MVP, while supporting optional Raycast control?

## Candidate architectures researched

### A. Native-only display engine (CoreGraphics transactions)

Description:

- Build all display profile application logic with CoreGraphics reconfiguration APIs.

Pros:

- No external executable dependency.

Cons:

- Higher engineering complexity for robust profile reconstruction.
- Harder to match proven behavior of existing multi-display tooling quickly.

Research basis:

- CoreGraphics supports configuration transactions and callbacks but exposes no simple "hard disable attached external display" single-call API.

### B. Hybrid app with `displayplacer` backend (recommended)

Description:

- Build a native menu bar app in Swift.
- Execute deterministic `displayplacer` commands for internal-only and extended profiles.

Pros:

- Fastest path to robust behavior.
- Existing workflows and profile model are proven in production usage.
- Clear CLI contracts for list/apply operations.

Cons:

- External binary dependency.
- `displayplacer` relies on private display frameworks internally, which increases long-term platform-risk and is not App Store friendly.

### C. Raycast-first (scripts/extension only)

Description:

- Skip native app and rely on Raycast commands/scripts for control.

Pros:

- Fast keyboard workflow.

Cons:

- Weak persistent state/status UX.
- Worse recovery UX for profile drift.
- Ties core functionality to a third-party launcher.

Conclusion:

- Raycast is best as an optional control surface, not the system of record.

## Recommended architecture (detailed)

### 1) App shell

- SwiftUI app using `MenuBarExtra` for primary interaction.
- Agent-style app (`LSUIElement=1`) so there is no Dock icon.
- Commands in menu:
  - `Toggle Display Mode`
  - `Switch to Internal Only`
  - `Restore Extended`
  - `Re-detect and rebuild profiles`
  - `Auto-restore when external returns`
  - `Quit`

### 2) Core modules

- `DisplayEngine` protocol
  - `listDisplays()`
  - `applyProfile(_:)`
  - `validateProfile(_:)`
- `DisplayplacerEngine` implementation
  - Runs `displayplacer` via `Process` (`NSTask`) with explicit arguments (no shell interpolation).
  - Captures stdout/stderr via pipes.
  - Uses timeout + serialized execution queue.
- `ProfileStore`
  - Stores `internalOnly` and `extended` profile commands in JSON under app support.
  - Stores metadata: last success, display identity fingerprints.
- `DisplayObserver`
  - Uses CoreGraphics reconfiguration callback to react to topology changes.
  - Debounces events before re-validation/rebuild.
- `ModeCoordinator`
  - State machine: `internalOnly`, `extended`, `unknown`, `applying`, `error`.
  - Single entry point for all actions (menu + Raycast bridge).

### 3) Toggle algorithm

Bootstrapping:

1. Run `displayplacer list`.
2. Parse current setup and derive:
   - `extendedProfile` (current full setup)
   - `internalOnlyProfile` (internal display enabled as primary, externals disabled)
3. Persist both profiles.

Apply internal-only:

1. Acquire operation lock.
2. Execute `internalOnlyProfile`.
3. On success: mark state `internalOnly`.
4. On failure: keep previous state, expose actionable error.

Restore extended:

1. Acquire operation lock.
2. Execute `extendedProfile`.
3. If profile mismatch fails, run guided recovery:
   - re-detect displays
   - rebuild profiles
   - retry once
4. Update state.

### 4) Display identity strategy (critical)

`displayplacer` supports multiple screen-id types and documents potential ID switching due wake/connect race conditions.

Implementation decision:

- Persist multiple identifiers per display (`persistent`, `contextual`, `serial` when available).
- Prefer persistent ID first.
- Fallback order during rebuild/validation:
  1. persistent
  2. serial
  3. contextual
- If mapping confidence drops below threshold, force `Re-detect and rebuild profiles` flow.

Inference from source behavior:

- This fallback strategy is likely necessary for USB-dongle setups where ordering/race behavior can vary.

### 5) Raycast integration model

Recommended bridge:

- Native app remains source of truth.
- Raycast commands trigger actions through custom URL scheme or local CLI bridge.

Command set:

- `toggle`
- `internal-only`
- `restore-extended`
- `status`

Why:

- Avoid duplicating profile logic in extension.
- Preserve one state machine and one logging path.

### 6) Startup and background behavior

- Provide "Launch at login" using `SMAppService.mainApp`.
- On app launch:
  - load profiles
  - verify displayplacer availability
  - validate profiles against current topology
  - set status icon state

### 7) Dependency and packaging strategy

Option 1 (recommended MVP): Require Homebrew `displayplacer`.

- Pros: simpler signing/distribution while validating product value.
- Cons: install prerequisite.

Option 2: Bundle `displayplacer` binary inside app resources.

- Pros: better user onboarding.
- Cons: more signing/notarization complexity and maintenance burden.

Risk note:

- `displayplacer` source/build links private frameworks (`DisplayServices`, `CoreDisplay`, `SkyLight`, etc.).
- This is a practical workaround but a strategic maintenance risk.

### 8) Security and robustness decisions

- No shell command string concatenation for action execution.
- Use `Process.executableURL + arguments` only.
- Serialize all display mutations.
- Add operation timeout and explicit cancellation.
- Keep command/log redaction for user paths or identifiers where needed.

### 9) Observability

- Structured log entries for:
  - action requested
  - profile selected
  - command result/exit status
  - stderr summary
  - recovery action taken
- Expose quick `Open Logs` entry in menu.

### 10) Testing strategy for MVP

Unit tests:

- Profile parser from `displayplacer list` sample outputs.
- ID fallback mapping logic.
- State machine transitions and retry behavior.

Integration tests (local/manual automation):

- External power drop simulation workflow.
- Recovery after reconnect.
- Behavior after display ID changes.
- Raycast command roundtrip.

## High-confidence implementation recommendation

Build the app as:

1. Native Swift menu bar agent (`MenuBarExtra`).
2. `DisplayplacerEngine` for profile apply/list.
3. Deterministic profile/state manager with explicit recovery.
4. Optional Raycast command bridge.

This gives the best balance of robustness, speed to MVP, and user experience for your exact failure mode.

## Sources

Apple APIs (primary):

- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDirectDisplay.h`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/Foundation.framework/Headers/NSTask.h`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ServiceManagement.framework/Versions/A/Headers/SMAppService.h`
- [MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra)
- [Launch Services Keys (`LSUIElement`)](https://developer.apple.com/library/archive/documentation/General/Reference/InfoPlistKeyReference/Articles/LaunchServicesKeys.html)

Display tooling:

- [displayplacer README](https://github.com/jakehilborn/displayplacer/blob/master/README.md)
- [displayplacer Makefile (framework links)](https://raw.githubusercontent.com/jakehilborn/displayplacer/master/src/Makefile)
- [Homebrew displayplacer formula](https://formulae.brew.sh/api/formula/displayplacer.json)

Raycast:

- [Raycast API reference](https://developers.raycast.com/api-reference)
- [Raycast manifest/lifecycle](https://developers.raycast.com/information/lifecycle/manifest)
- [Raycast script commands](https://developers.raycast.com/information/lifecycle/script-commands)
- [Raycast extension source: displayplacer package metadata](https://raw.githubusercontent.com/raycast/extensions/main/extensions/displayplacer/package.json)
- [Raycast extension source: displayplacer command execution helper](https://raw.githubusercontent.com/raycast/extensions/main/extensions/displayplacer/src/utils/displayplacer.ts)
