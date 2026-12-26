# MILESTONE 2.5 — STEP 1 REPORT: Camera2D Mutability & Region Localization

**Date:** 2026-12-25  
**Scope:** Step 1 only — Camera2D minimal mutators + region localization keys.  
**Status:** COMPLETE (Step 1). Steps 2–7 NOT started.  
**Evidence labels:** `Implemented` • `Source-Verified` • `Unit-Tested` • `Build-Verified` • `Device-Verified` • `Blocked` • `Pending`

---

## Summary

Step 1 of M2.5 Phase B is complete. Two areas were touched:

1. **Camera2D mutators** (`lib/core/camera/camera2d.dart`): Added `setViewport`, `setBounds`, `setProjectionScale`, `snapTo` so camera state can be updated without recreating the instance when switching regions or resizing viewports. All existing M2.4 invariants preserved.
2. **Region localization keys** (`lib/core/i18n/app_locale.dart`): Added `region_city_main` and `region_wilderness_north` in Arabic (RTL default) and English (LTR).

No Camera2D integration into GameController/GameScreen. No RegionManager, WorldObject, overworld movement, or rendering changes. These belong to Steps 2–7.

---

## Changed Files

| File | Change Type | Description |
|---|---|---|
| `lib/core/camera/camera2d.dart` | Modified | Made `projectionScale`, `boundsMinX/Y/MaxX/Y`, `viewportWidth/Height` non-final. Added `setViewport`, `setBounds`, `setProjectionScale`, `snapTo` mutators with non-finite guards. |
| `lib/core/i18n/app_locale.dart` | Modified | Added `region_city_main` and `region_wilderness_north` keys to both `_en` and `_ar` maps. |
| `test/milestone2_5_test.dart` | New | 24 tests covering all mutators, invalid inputs, bounds handling, snapping, and localization keys. |
| `gdd/COMPASS.md` | Modified | Updated Current Stage, Rendering track progress, R-13 clarity, and Change Log. |
| `audit/MILESTONE_2_5_STEP_1_REPORT.md` | New | This report. |

---

## New API Behavior

### `setViewport(double width, double height)`

| Input | Behavior |
|---|---|
| Valid positive finite width/height | Updates `viewportWidth`/`viewportHeight`, re-clamps position via `_clampBounds()`. Position and zoom preserved. |
| Zero or negative width/height | Ignored; current values retained. |
| Non-finite (NaN/Infinity) | Ignored; current values retained. |
| Position/zoom impact | None. Does not reset `positionX/Y` or `zoom`. |

### `setBounds({double? minX, double? minY, double? maxX, double? maxY})`

| Input | Behavior |
|---|---|
| Valid finite edges | Updates only the provided edges; omitted edges unchanged. Reversed edges normalized during `_clampBounds()`. Position re-clamped. |
| Non-finite edge | Cleared (treated as null) via `_finiteOrNull()`. |
| Omitted edge (null) | Left unchanged (existing value preserved). |
| Position/zoom impact | Position re-clamped; zoom unchanged. |

### `setProjectionScale(double scale)`

| Input | Behavior |
|---|---|
| Valid finite non-zero scale | Updates `projectionScale`, re-clamps bounds. Position and zoom preserved. |
| Zero scale | Ignored; current scale retained (matches constructor guard). |
| Non-finite scale | Ignored; current scale retained. |
| Negative scale | Accepted (matches constructor behavior: only `== 0` and non-finite are rejected). |
| Position/zoom impact | None. Does not reset `positionX/Y` or `zoom`. |

### `snapTo(double x, double y)`

| Input | Behavior |
|---|---|
| Valid finite x/y | Sets `positionX/Y` and `targetX/Y` to x/y, then `_clampBounds()` clamps position within bounds. Camera stays at snapped point (no drift). |
| Non-finite x or y | Ignored; position and target unchanged. |
| Out-of-bounds coordinates | Position clamped to bounds; target set to requested value (clamp prevents drift on next `update()`). |

---

## Invalid-Input Handling Summary

All mutators preserve the M2.4 non-finite safety contract:
- **No NaN or Infinity ever enters camera state.** Invalid inputs are silently ignored or cleared to null.
- **Existing constructor guards unchanged:** `_finiteOr`, `_finiteOrNull`, `_clampZoom`, `denom == 0` guards in projection helpers all remain intact.
- **Position/zoom preservation:** Viewport and projection-scale updates never reset camera position or zoom.

---

## Test Results

### `flutter test` — **149/149 passed** (was 125/125 before Step 1)

**All 23 M2.4 tests preserved** (test/milestone2_4_test.dart unchanged):
- camera follow converges, zoom clamping, bounds clamping, idle stable, invalid dt ignored
- viewport-aware bounds, viewport larger than world centers, non-finite scale safe
- frame rate consistency, screen-pixel viewport bounds, isometric vertical conversion
- bounds all four edges, reversed bounds normalized, invalid bounds ignored
- non-finite initial position/target, invalid viewport dimensions, invalid zoom config
- non-zero Z inverse limitation, zoom anchoring (3 tests)

**24 new M2.5 Step 1 tests** (test/milestone2_5_test.dart):
- `setViewport`: valid update, zero width, zero height, negative, non-finite (5 tests)
- `setProjectionScale`: valid update, zero, negative, non-finite (4 tests)
- `setBounds`: valid clamping, reversed normalization, non-finite cleared, partial update (4 tests)
- `snapTo`: valid with bounds clamping, valid inside bounds, non-finite ignored, target sync (4 tests)
- Mutator preservation: viewport doesn't reset zoom/target, scale doesn't reset zoom/position, bounds doesn't reset zoom (3 tests)
- Localization: `region_city_main` EN/AR, `region_wilderness_north` EN/AR (4 tests)

### `flutter analyze` — **0 issues**

### `dart analyze server/coop_server.dart` — **0 issues**

---

## R-13 Status

R-13 remains **`[~]` partial** (not fully complete):
- **Camera2D foundation** (lerp/zoom/look-ahead/`screenToWorld`): Complete under M2.4.
- **Camera2D mutators** (`setViewport`/`setBounds`/`setProjectionScale`/`snapTo`): Complete under M2.5 Step 1.
- **Pause repaint gating** (`DungeonPainter.shouldRepaint` when paused): Still Planned — M2.5 Step 4.
- **`RepaintBoundary`**: Still Planned — M2.5 Step 4.
- **Static `TextPainter` caching**: Still Planned — M2.5 Step 5.

No risk status change in `audit/TECHNICAL_RISKS.md` (R-13 remains `Planned`; Step 1 does not address pause gating or TextPainter caching).

---

## Strict Exclusions Confirmed

None of the following were touched:
- GameController / GameScreen integration — NOT done (Step 4)
- GameSimulation / overworld movement — NOT done (Step 3)
- RegionManager / WorldObject / WorldRegionData — NOT done (Step 2)
- DungeonPainter — NOT modified
- IsoProjection — NOT modified
- SgJoystick — NOT modified
- Rendering, culling, region transitions — NOT implemented
- Save schemas — NOT modified
- Flame or networking — NOT introduced
- Android device installation — NOT performed

---

## Remaining Limitations

- `Camera2D` is pure Dart and not yet wired into any renderer; no visual/device verification of camera behavior (deferred to M2.5 Steps 4–5 and Step 7).
- `screenToWorldY()` assumes z = 0 (documented M2.4 limitation, unchanged).
- R-13 rendering perf items (pause repaint gating, RepaintBoundary, TextPainter cache) remain unimplemented.

---

## Steps 2–7 Status

**NOT STARTED.** Awaiting explicit authorization before proceeding:
- Step 2: Pure-Dart Region Manager & Minimal World Content
- Step 3: Simulation Overworld Movement & Dungeon Return State
- Step 4: Camera2D Integration in GameController + Pause Repaint Gating (R-13)
- Step 5: OverworldRenderer + DungeonPainter Integration + TextPainter Cache (R-13)
- Step 6: Mobile Joystick in Overworld + Minimal Region Indicator
- Step 7: Full Verification & Documentation Update

**STOP.** Await further authorization.
