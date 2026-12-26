# MILESTONE 2.4 — COORDINATE CORRECTION REPORT

Date: 2026-12-25

## Root cause
Viewport dims were treated as world units instead of screen pixels; ignored projectionScale and ySquash for visible extents.

## Corrections
- viewportWidth/Height now screen pixels.
- Half extents: halfX = w/(2*scale*zoom); halfY = h/(2*scale*zoom*0.66).
- Bounds clamp camera to keep visible ground viewport within world bounds; oversized viewport centers.
- Reversed bounds normalized in _clampBounds; non-finite bounds dropped (null).
- zoomAnchoredToScreen added (screen-point anchoring).
- Non-zero-Z inverse documented (assumes z=0).

## Files
- lib/core/camera/camera2d.dart
- test/milestone2_4_test.dart

## Tests
- Before: 19 tests in file; 112 total.
- After: 30 tests in file; 123 total. Delta +11.
- flutter analyze: 0 issues.
- flutter test: 123/123 passed.
- Android debug APK build: SUCCESSFUL.

## Status
M2.4 remains PARTIALLY COMPLETE (unit-tested + build-verified; no device verification).
STOP. M2.5 not started.
