# Phase 01 Research: Feasibility Baseline

Date: 2026-02-13  
Scope: Validate whether macOS can reliably detect monitor power loss and provide a practical workaround.

## Problem summary

When external monitor power drops, the HDMI/USB dongle can remain connected. macOS may still treat the external display as attached, leaving the desktop extended into a non-visible screen.

## Findings

1. Direct "physical power state" detection is not reliably exposed as a first-class, app-level signal for this setup.
2. CoreGraphics provides display lifecycle/state APIs (`online`, `active`, `asleep`) and reconfiguration callbacks, but not a dedicated "force external display hard-off while attached" API.
3. A practical and proven workaround is to apply explicit display layout states (internal-only vs extended) through display configuration tooling.
4. `displayplacer` supports disabling/enabling displays and applying saved layouts, which maps well to one-click toggling.

## Conclusion

The best practical solution is a menu bar utility that toggles between:

- `Internal-only` layout (external disabled in layout config)
- `Extended` layout (external restored)

This avoids trying to infer unreliable monitor power telemetry.

## Evidence and sources

Primary API evidence (local SDK headers):

- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h:35`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h:52`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h:68`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h:138`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDisplayConfiguration.h:176`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDirectDisplay.h:282`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDirectDisplay.h:288`
- `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk/System/Library/Frameworks/ApplicationServices.framework/Frameworks/CoreGraphics.framework/Headers/CGDirectDisplay.h:293`

External:

- [displayplacer (GitHub)](https://github.com/jakehilborn/displayplacer)
- [displayplacer (Homebrew formula)](https://formulae.brew.sh/formula/displayplacer)
