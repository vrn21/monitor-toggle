# Phase 04 Research: Branding and README Landing Page

Date: 2026-02-13  
Scope: Create a stronger product identity and a landing-page style README that helps users understand value and run the app quickly.

## Naming exploration

Candidate names considered:

1. `DockSentry`
2. `ScreenRescue`
3. `DisplayLifeline`
4. `PortGuard`

Recommended name: `DockSentry`

Rationale:

1. Matches the real-world failure point (USB-C/HDMI dock chain).
2. Conveys protection and reliability without sounding overly technical.
3. Works well as a menu bar utility brand and in one-line product copy.

Brand line:

`DockSentry keeps your Mac usable when external display power disappears.`

## UX messaging priorities

README should answer in this order:

1. What problem does this solve?
2. What does it look like?
3. How do I install and run it quickly?
4. How do I recover if something fails?

## Visual direction

1. Tone: practical, reliable, low-friction.
2. Color system:
   - Night blue (`#081A2E`)
   - Slate (`#1E3A5F`)
   - Teal (`#2FA7A0`)
   - Signal amber (`#F8B34B`)
3. Motifs: menu bar control, laptop + external display state transitions.

## README information architecture

1. Hero banner and one-line value proposition.
2. Quick demo media.
3. Feature summary.
4. Fast install path (copy/paste commands).
5. Core usage flow (Internal Only / Restore Extended / Auto-restore).
6. Raycast bridge section.
7. Troubleshooting and logs path.
8. Security-distribution note (current build model).

## Deliverables in implementation

1. `assets/branding/banner.svg`
2. `assets/demo/navbar-demo.mp4` (+ generation script)
3. Rewritten `README.md` as a concise landing page
