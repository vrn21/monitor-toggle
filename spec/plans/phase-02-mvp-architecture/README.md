# Phase 02 Plan: MVP Architecture and Delivery

Date: 2026-02-13  
Phase: Plan (no implementation in this phase)

## Goal

Deliver a polished MVP menu bar utility for macOS (Apple Silicon) that reliably switches between:

1. `Internal Only` (safe mode when external power fails)
2. `Extended` (restore previous external workspace)

## Planning outputs for this phase

1. Technical architecture
2. Component boundaries and contracts
3. Build and packaging strategy
4. Test and validation strategy
5. Milestone plan with acceptance criteria
6. Risk register and mitigations

## Scope (MVP)

1. Native macOS menu bar app (no Dock icon).
2. Deterministic toggle actions:
   - `Toggle Display Mode`
   - `Switch to Internal Only`
   - `Restore Extended`
3. Profile persistence:
   - `extendedProfile`
   - `internalOnlyProfile`
4. Profile rebuild:
   - `Re-detect and rebuild profiles`
5. Action/status feedback in menu.
6. Optional auto-restore setting when external display is back.
7. Optional Raycast integration as command bridge (not source of truth).

## Non-goals (MVP)

1. Full custom display editor UI.
2. App Store distribution.
3. Advanced multi-monitor profile management UI.
4. Full DDC/CI monitor power control.

## Architecture plan

### 1) App layer

- SwiftUI App with `MenuBarExtra`.
- App runs as agent (`LSUIElement=1`).
- Minimal settings window only if needed for logs/debug and startup settings.

### 2) Domain layer

- `ModeCoordinator`
  - Single state machine for mode transitions.
  - States: `unknown`, `internalOnly`, `extended`, `applying`, `error`.
  - Guarantees serialized operations.

- `ProfileManager`
  - Builds profiles from `displayplacer list`.
  - Validates profiles against current display topology.
  - Persists and loads versioned JSON config.

- `DisplayIdentityResolver`
  - Maintains stable mapping using prioritized identifiers:
    1. persistent ID
    2. serial ID
    3. contextual ID

### 3) Infrastructure layer

- `DisplayEngine` protocol:
  - `listDisplays() -> DisplaySnapshot`
  - `apply(profile: DisplayProfile) -> Result`
  - `isAvailable() -> Bool`

- `DisplayplacerEngine`:
  - Executes `displayplacer` through `Process` (`executableURL + arguments`).
  - Captures stdout/stderr.
  - Applies timeout and cancellation.

- `DisplayObserver`:
  - Uses CoreGraphics display reconfiguration callback.
  - Debounces events before re-validation.

- `LogStore`:
  - Structured local logs with timestamped events and command outcomes.

## Data model plan

Persisted file:

- `~/Library/Application Support/MonitorToggleApp/config.json`

Schema (v1):

1. `schemaVersion`
2. `lastKnownMode`
3. `profiles.internalOnly.command`
4. `profiles.extended.command`
5. `displayFingerprints[]`
6. `settings.autoRestore`
7. `timestamps.lastRebuild` and `timestamps.lastSuccess`

## UX interaction plan

Menu entries:

1. `Toggle Display Mode`
2. `Switch to Internal Only`
3. `Restore Extended`
4. `Re-detect and rebuild profiles`
5. `Auto-restore when external returns` (checkbox)
6. `Open Logs`
7. `Quit`

Status behavior:

1. Icon state reflects current mode.
2. While applying, show busy state.
3. On failure, show concise error and immediate recovery action.

## Raycast plan

Strategy:

- Keep Raycast as optional adapter over native app actions.
- App remains single source of truth for mode and profile logic.

Commands:

1. `toggle`
2. `internal-only`
3. `restore-extended`
4. `status`

Bridge options (in order):

1. Custom URL scheme handled by app.
2. Small local CLI helper that forwards actions to app.

## Build and dependency plan

MVP dependency decision:

1. Require `displayplacer` installed by Homebrew.
2. On startup, verify binary availability.
3. If missing, show guided install command.

Reason:

- Lowest engineering risk and fastest reliable delivery for MVP.

Future option:

- Bundle dependency for improved onboarding after MVP stability is proven.

## Quality and testing plan

Unit tests:

1. `displayplacer list` parser fixtures.
2. Identifier mapping fallback logic.
3. State machine transitions and retry logic.
4. Config persistence and migration v1.

Integration/manual validation:

1. Baseline toggle with stable external display.
2. External power drop while connected through dongle.
3. Reconnect with changed display IDs.
4. Recovery via `Re-detect and rebuild`.
5. Raycast command path to app action.
6. Launch-at-login behavior.

Performance and reliability targets:

1. Internal-only action start < 300ms after click.
2. Action completion bounded by timeout.
3. No concurrent display mutation actions.

## Security and robustness standards

1. No shell interpolation for command execution.
2. Strict input validation for any profile command generation.
3. Fail-safe rollback to last known valid state when apply fails.
4. Deterministic retries (single retry after rebuild).
5. Structured error codes for UI messages.

## Milestone plan (implementation phase reference)

M1: Project bootstrap

1. SwiftUI menu bar app scaffold, agent config, logging setup.
2. Acceptance:
   - app launches as menu bar utility
   - menu actions stubbed and clickable

M2: Engine and profiles

1. `DisplayplacerEngine` + `ProfileManager` + parser.
2. Acceptance:
   - app can list displays
   - profiles are generated/persisted

M3: Mode switching and recovery

1. `ModeCoordinator` and actual apply flows.
2. Acceptance:
   - `Internal Only` and `Restore Extended` work
   - failed apply surfaces clear recovery path

M4: Observer and auto-restore

1. Display callback integration + debounce + optional auto-restore.
2. Acceptance:
   - reconnect triggers validation and optional restore behavior

M5: Raycast bridge and hardening

1. URL/CLI bridge + command handling.
2. Acceptance:
   - Raycast commands invoke app actions reliably

M6: MVP polish

1. Error copy, logs UX, startup checks, smoke matrix.
2. Acceptance:
   - all planned manual scenarios pass
   - documented known limitations

## Risks and mitigations

R1: Display ID instability across reconnect/race conditions

1. Mitigation: multi-ID mapping fallback + rebuild flow.

R2: Dependency risk (`displayplacer` behavior changes)

1. Mitigation: version check at startup + tested version range + clear error guidance.

R3: Private-framework-based backend dependency

1. Mitigation: isolate dependency behind `DisplayEngine` protocol so backend can be swapped.

R4: Concurrent action conflicts

1. Mitigation: serialized operation queue + in-flight guard.

## Definition of done for Phase 03 implementation

1. User can recover to internal-only from menu in one action.
2. User can restore extended layout in one action.
3. Profile drift is recoverable by one rebuild action.
4. App provides clear state and error feedback.
5. Optional Raycast commands trigger the same core action pipeline.

## Approval gate

After this plan is approved, proceed to Phase 03 (Implement) with this exact milestone order.
