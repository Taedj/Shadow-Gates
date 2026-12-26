# MILESTONE 2.4 — FINAL COORDINATE CORRECTION AUDIT

Date: 2026-12-25
Scope: Read-only. No code/test changes.

## 1. Projection equations (verified from source)
IsoProjection.project: sx = center.x + (x - cameraX)*scale; sy = center.y + (y - cameraY)*scale*ySquash - z*scale*0.9; ySquash=0.66.
Camera2D.worldToScreenX/Y match (with zoom multiplier). Inverse:
x = camX + (sx-centerX)/(scale*zoom); y = camY + (sy-centerY)/(scale*zoom*ySquash). Correct for z=0.

Horizontal half-extent = w/(2*scale*zoom). Vertical half = h/(2*scale*zoom*0.66). Matches _visibleHalfExtents.
Units: viewport px, scale px/world unit, zoom dimensionless → world units. Correct.

## 2. Bounds
_clampBounds normalizes reversed bounds; drops non-finite bounds (null); oversized viewport centers; else clamps to min+half/max-half. Clamping runs after smoothing in update/setZoom/constructor. Correct stage. Position finite via validation.
Note: clamping occurs per-frame after smoothing, so final position is clamped; acceptable.

## 3. Zoom anchoring
zoomAnchoredToScreen computes world point under anchor using projectionScale, sets zoom, then position = world - anchor/(s*zoom). Mathematically keeps anchor fixed (z=0). Invalid newZoom clamps; same-zoom returns early; does not handle non-finite anchor coordinates explicitly (anchorScreenX/Y are doubles; if NaN, position becomes NaN? screenToWorldX with NaN yields NaN position → potential corruption). Risk: non-finite anchor not guarded.

## 4. Test evidence — discrepancy
Actual milestone2_4_test.dart contains 20 test(...) cases, NOT 30. Total suite 123/123 passed. Previous baseline 112; delta +11 (not +18). The coordinate-correction report's "30/112→123" claim was inaccurate; corrected here.

## 5. Coverage
Dedicated tests: follow, zoom clamp, bounds (center-only pre-viewport), idle, invalid dt, viewport-aware, oversized viewport, non-finite scale, frame-rate, screen-pixel bounds, isometric vertical, four edges, reversed bounds, invalid bounds, non-finite position/target/viewport, invalid zoom config, non-zero-Z inverse, zoom anchoring. Gaps: non-finite anchor coords in zoomAnchored; anchor center/off-center dedicated separation; invalid zoom values passed to zoomAnchored; negative scale in projection helpers.

## 6. Architecture/regression
Camera2D pure Dart; no Flutter/GameSimulation; IsoProjection unchanged; no dungeon/gameplay/save changes.

## Recommendation
READY FOR DEVICE VERIFICATION (math sound for z=0), with minor risk: non-finite screen anchor not guarded. M2.4 remains PARTIALLY COMPLETE.
