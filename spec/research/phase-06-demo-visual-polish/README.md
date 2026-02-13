# Phase 06 Research: Demo Visual Polish and Readability

Date: 2026-02-13

## Objective

Resolve final visual quality issues in generated demo media:

1. dropdown/menu content must be clearly visible
2. screen visuals must look more realistic from a third-person view
3. remove unsupported/uncertain typography assumptions

## Findings

1. Low-contrast dark menu over vivid background reduced text legibility.
2. Prior display mockups were too abstract and did not resemble real app windows.
3. Instrumental/Instrument Sans availability cannot be guaranteed across render environments.

## Direction

1. Switch to high-contrast light dropdown with dark text.
2. Render realistic window chrome and content blocks inside display frames.
3. Use system fonts only for deterministic rendering.
4. Keep macOS wallpaper-like backdrop but reduce visual clutter.
