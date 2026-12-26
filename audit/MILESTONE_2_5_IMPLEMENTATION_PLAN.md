# MILESTONE 2.5 — WORLD RENDERING & REGION LOADING
## Phase A: Implementation Planning and Integration Audit (READ-ONLY)

> **Date:** `2026-12-25`  
> **Scope:** Read-only planning & integration audit. **Zero** source code, test, GDD, risk-record, or historical report edits were made.  
> **Active Target:** **Android mobile only** (`sensorLandscape`, Arabic RTL default + live EN LTR toggle).  
> **Rendering Engine:** Existing Flutter `CustomPainter` (`DungeonPainter`) + `IsoProjection` + pure-Dart `Camera2D` (no Flame migration).  
> **Initial Playable World:** `kInitialWorld` only — `city_main` and `wilderness_north`.

---

## Legend: Fact vs. Recommendation vs. Open Question

- **`[VERIFIED]`** — Directly observed in the current repository source files or docs.
- **`[RECOMMENDED]`** — Proposed engineering design for M2.5 Phase B (not yet implemented).
- **`[DECISION]`** — Unresolved choice requiring explicit approval before implementation begins.

---

## 1. Current Architecture Findings (Exact Source References)

### 1.1 Pure-Dart Core Foundations (Exist, Currently Unwired)
- **`[VERIFIED]` `lib/core/camera/camera2d.dart` (184 lines):**
  - Standalone pure-Dart class importing only `dart:math`.
  - Uses exponential smoothing (`k = 1 - exp(-followStrength * dt)`), look-ahead (`targetX = tx + vvx * lookAhead`), zoom clamping (`minZoom..maxZoom`), screen-pixel viewport-aware `_visibleHalfExtents()`, `zoomAnchoredToScreen()`, non-finite guards, and `worldToScreenX/Y` / `screenToWorldX/Y` matching `IsoProjection.ySquash = 0.66` and Z factor `0.9`.
  - **Key constraint found:** `projectionScale`, `boundsMinX/Y/MaxX/Y`, `viewportWidth`, and `viewportHeight` are all **`final` fields** set only in the constructor (lines 43–55). There is no mutation API (`setViewport`, `setBounds`, `setProjectionScale`) to update them when switching between regions/dungeons or resizing viewports without recreating `Camera2D`.
  - **Not referenced anywhere else in `lib/`** (confirmed via repo-wide search).
- **`[VERIFIED]` `lib/core/models/world.dart` (111 lines):**
  - Defines `WorldPosition`, `RegionType { city, wilderness, dungeon, tower }`, `RegionBounds` (`minX <= maxX`, `minY <= maxY`, inclusive `contains()`), `Region` (`id`, `nameKey`, `type`, `bounds`, `neighborIds`), and `WorldDefinition` (`id`, `regions`, `startRegionId`, `regionById`, `hasRegion`, `regionForPosition`).
  - `WorldDefinition.regionForPosition()` evaluates regions **in registration order** — first match wins, guaranteeing deterministic boundary ownership with zero ambiguity.
  - `kInitialWorld` defines exactly two regions:
    - `city_main` (`RegionType.city`): `[-20, 20] × [-20, 20]` (`40 × 40` units), `neighborIds: ['wilderness_north']`, `nameKey: 'region_city_main'`.
    - `wilderness_north` (`RegionType.wilderness`): `[-40, 40] × [-60, -20]` (`80 × 40` units), `neighborIds: ['city_main']`, `nameKey: 'region_wilderness_north'`.
  - Shared boundary seam: **`y = -20`, `x ∈ [-20, 20]`**, owned by `city_main` because `city_main` is registered first.
  - **Geometry finding:** The union of `city_main` and `wilderness_north` is an **inverted T-shape**, **not a rectangle**. The southwest `[-40, -20) × (-20, 20]` and southeast `(20, 40] × (-20, 20]` quadrants are **outside any region** (`regionForPosition` returns `null`).
  - **Not referenced anywhere else in `lib/`.**
- **`[VERIFIED]` `lib/core/i18n/app_locale.dart`:**
  - Localization keys `region_city_main` and `region_wilderness_north` do **not** exist yet.

### 1.2 Simulation & Phase Loop
- **`[VERIFIED]` `lib/core/systems/simulation.dart` (3,656 lines):**
  - `GamePhase` (`lib/core/models/enums.dart:152–157`) has only `hub`, `inDungeon`, `victory`, `defeat` — no `overworld` phase.
  - `playerX`, `playerY`, `playerVx`, `playerVy`, `moveInputX`, `moveInputY` live at lines 36–41.
  - `tick(double rawDt)` (line 726): clamps `dt` to `0.0..0.05`. At lines 747–750:
    ```dart
    if (phase == GamePhase.hub) {
      playerAnimPhase += dt * 3.0;
      return;
    }
    ```
    Player movement (`_updatePlayer(dt)`) **does not execute in `hub`**. It only executes when `phase == GamePhase.inDungeon`.
  - `returnToHub()` (line 647): clears `enemies`, `corpses`, `projectiles`, `telegraphs`, `hazards`, zeros `moveInputX/Y`, restores HP/MP, **does not restore a prior overworld `(playerX, playerY)`**.
  - `enterGate()` (line 581) and `enterTowerFloor()` (line 517): overwrite `playerX = 0; playerY = 0; playerVx = 0; playerVy = 0;` and regenerate `layout`.
  - Bounds clamping in `_resolveBoundsAndPillars` (lines 2723–2730) is hardcoded to `±layout.halfWidth` / `±layout.halfHeight`.
- **`[VERIFIED]` `lib/core/systems/dungeon_generator.dart` (66 lines):**
  - `DungeonLayout` is cleanly separate from `WorldDefinition`/`Region` (`rank`, `halfWidth`, `halfHeight`, `pillars`, `totalWaves`, `seed`).

### 1.3 Engine Bridge, Projection & Renderer
- **`[VERIFIED]` `lib/engine/iso_projection.dart` (25 lines):**
  - Oblique 2.5D projection:
    - `sx = center.dx + (x - cameraX) * scale`
    - `sy = center.dy + (y - cameraY) * scale * 0.66 - z * scale * 0.9`
- **`[VERIFIED]` `lib/engine/game_controller.dart` (257 lines):**
  - Single Flutter `Ticker` drives `_onTick(Duration elapsed)` → `sim.tick(dt)` → `_autoSaveIfNeeded()` → `frameTick.value++` → throttled `notifyListeners()` every 4th tick (`~15Hz`).
  - Does **not** currently own a `Camera2D` or know the canvas viewport `Size`.
  - `frameTick.value++` fires unconditionally on every tick, **even when `sim.paused == true`** (`R-13`).
- **`[VERIFIED]` `lib/engine/dungeon_painter.dart` (744 lines):**
  - Inline camera logic (lines 23–36): `baseScale = min(w/23, h/15).clamp(24.0, 56.0)`, `camX = playerX * 0.35`, `camY = playerY * 0.35` in dungeon; `(0, 0)` in hub; sinusoidal shake applied to `center`.
  - Depth-sorts pillars, shadows, enemies, remote hunters, and player by raw ground `y` (lines 51–121).
  - `shouldRepaint(...) => true` always returns `true` (line 738).
  - Allocates new `TextPainter` every frame in `_drawCorpses` (lines 480–492) and `_drawFloatingTexts` (lines 595–611) (`R-13`).
  - `_drawMiniRadar` (lines 644–652) uses hardcoded `left: 12.0, top: 66.0` (ignores `SafeArea` and RTL — `R-15`).
- **`[VERIFIED]` `lib/engine/procedural_rig.dart` (460 lines):**
  - Pure Canvas vector rigs (`drawHunter`, `drawShadowUnit`, `drawEnemy`) taking `(Canvas, IsoProjection, ...)`. Ready to reuse unchanged for overworld entities.

### 1.4 UI & Mobile Controls
- **`[VERIFIED]` `lib/ui/game_screen.dart` (1,101 lines):**
  - `CustomPaint(painter: DungeonPainter(...))` (lines 144–150) is **not wrapped in a `RepaintBoundary`** and does not report viewport `Size` to `GameController`.
  - `SgJoystick` (lines 153–166) is only mounted when `sim.phase == GamePhase.inDungeon && !sim.paused && _modal == _ActiveModal.none`. In `hub`, **no touch joystick is shown**.
  - Save recovery UI (`SaveStatusIndicator` & `CorruptSaveRecoveryScreen`) is already wired (`R-17`).

---

## 2. Proposed Component & Class Responsibilities `[RECOMMENDED]`

Keep core world/region/camera logic **pure Dart** (zero Flutter imports) and keep Flutter painting/widgets in `lib/engine/` and `lib/ui/`.

| Component | Path | Layer | Responsibility |
| :--- | :--- | :--- | :--- |
| **`Camera2D`** *(minimal extension)* | `lib/core/camera/camera2d.dart` | Pure Dart | Smooth follow, zoom, look-ahead, bounds clamping, `worldToScreen`/`screenToWorld`. Add minimal setters (`setViewport`, `setBounds`, `setProjectionScale`, `snapTo`) so state isn't lost on resize/mode switch. |
| **`WorldObject` & `WorldObjectKind`** | `lib/core/models/world_object.dart` *(new)* | Pure Dart | Minimal static prop schema: `id`, `regionId`, `kind` (`building`, `tree`, `rock`, `gateArch`, `banner`, `road`), `x`, `y`, `radius`, `height`, `scale`, `variant`. Zero Flutter types. |
| **`WorldRegionData`** | `lib/core/models/world_object.dart` *(new)* | Pure Dart | Immutable per-region visual/collision payload: `regionId`, `groundPaletteId`, `objects`, optional ground decals/paths. |
| **`RegionManager`** | `lib/core/systems/region_manager.dart` *(new)* | Pure Dart | Deterministic region lookup (`world.regionForPosition`), active/neighbor region tracking, load/unload lifecycle hooks for `activeRegionId + neighborIds`, walkable union containment/clamp for connected regions (handles the inverted-T geometry). |
| **`WorldCatalog` / `kInitialWorldContent`** | `lib/core/models/world_content.dart` *(new)* | Pure Dart | Minimal deterministic static props for `city_main` (plaza, guild hall silhouettes, central Gate portal, road leading north to `y = -20`) and `wilderness_north` (trees, rocks, trail continuing north from `(0, -20)`). No asset factory, minimal geometry only. |
| **`WorldRenderer` (or modular `OverworldPainter` helper)** | `lib/engine/overworld_renderer.dart` *(new)* | Engine / Canvas | Renders loaded regions (`ground`, `paths`, `boundary transition strip`, `WorldObject` props) with viewport culling and Z-aware depth sorting, delegating entity rendering to `ProceduralRig`. |
| **`Renderable` / Draw-Queue Adapter** | inside `lib/engine/overworld_renderer.dart` | Engine / Canvas | Thin abstraction `(sortY, draw)` allowing future sprite sheets, procedural rigs, or shader-backed drawables to share the exact same sorted pass without rewriting the pipeline. |
| **`DungeonPainter`** *(thin coordinator)* | `lib/engine/dungeon_painter.dart` | Engine / Canvas | Consumes camera snapshot (`camX`, `camY`, `zoom`, `shake`) rather than computing `player * 0.35`. Routes `hub`/overworld vs `inDungeon` drawing paths; preserves dungeon/tower rendering untouched. |
| **`GameController`** *(camera owner)* | `lib/engine/game_controller.dart` | Engine Bridge | Owns the single `Camera2D` instance, updates target/smoothing in `_onTick()`, exposes read-only camera snapshot for the painter, forwards viewport size/scale changes, gates `frameTick` when paused. |

---

## 3. Camera Integration Design & Data Flow `[RECOMMENDED]`

```text
GameScreen (LayoutBuilder)
   │ reports viewport Size(w, h) + computed baseScale (only when changed)
   ▼
GameController (owns single Camera2D)
   │ each Ticker frame (_onTick):
   │   1. sim.tick(dt)
   │   2. if !sim.paused:
   │        camera.setTarget(sim.playerX, sim.playerY, vx: sim.playerVx, vy: sim.playerVy)
   │        camera.update(dt)
   │   3. increment frameTick ONLY when dirty (not paused, or shake/banner/modal requires redraw)
   ▼
DungeonPainter (stateless CustomPainter, receives camera snapshot)
   │ builds IsoProjection(
   │   center: Offset(w * 0.5 + shakeX, h * 0.54 + shakeY),
   │   scale: baseScale * camera.zoom,
   │   cameraX: camera.positionX,
   │   cameraY: camera.positionY,
   │ )
   ▼
OverworldRenderer (active + neighbors) OR existing Dungeon draw pass
```

### Key Integration Details
1. **Viewport & Scale Supply:**
   - Compute `baseScale = min(size.width / 23.0, size.height / 15.0).clamp(24.0, 56.0)` in one shared helper (preserving existing `DungeonPainter` framing).
   - `GameScreen` wraps the canvas in `LayoutBuilder` and calls `controller.updateViewport(constraints.maxWidth, constraints.maxHeight, baseScale)` **only when values actually change** (avoids per-frame work).
2. **Projection Convention Preserved:**
   - `IsoProjection` stays **unchanged** (`ySquash = 0.66`, Z factor `0.9`). Passing `scale: baseScale * camera.zoom` keeps `IsoProjection.project()` mathematically identical to `Camera2D.worldToScreenX/Y()`.
3. **Camera Bounds Strategy Across Two Regions:**
   - **In Dungeon / Tower:** bounds = `[-layout.halfWidth, layout.halfWidth] × [-layout.halfHeight, layout.halfHeight]`, `followStrength: 10.0`, subtle `lookAhead: 0.08`.
   - **In Overworld (`city_main` + `wilderness_north`):**
     - **Option A (Simple, safe default for M2.5):** Clamp camera target/position to the **active region's bounds** with smooth lerp when crossing `y = -20`, OR to the **envelope of `{activeRegion} ∪ {loadedNeighbors}`** clamped horizontally to avoid exposing void outside `x ∈ [-20, 20]` when `y > -20`.
     - **Option B:** Use the bounding box of `kInitialWorld` (`[-40, 40] × [-60, 20]`) and paint non-playable outer abyss/mist outside region rectangles so void corners look intentional as distant horizon.
     - **`[RECOMMENDED]`:** Option B with distant dark mist/cliff skirt outside region polygons — guarantees **zero camera snapping/popping** at the `y = -20` city→wilderness seam while remaining mathematically trivial to extend for future regions.
4. **Avoiding Unnecessary Camera Updates / Repaints:**
   - Do **not** recreate `Camera2D` per frame or inside `DungeonPainter.paint()`.
   - When `sim.paused == true` and `sim.shakeIntensity <= 0` and no fade/banner changed, skip `camera.update(dt)` and skip `frameTick.value++`.
   - Add a `RepaintBoundary` around `CustomPaint` so HUD rebuilds (`~15Hz`) don't invalidate the world canvas, and canvas repaints (`~60Hz`) don't dirty HUD layers.

---

## 4. World Rendering Pipeline `[RECOMMENDED]`

For overworld rendering (keeping dungeon rendering completely separate):

1. **Backdrop & Distant Horizon:** Solid dark atmospheric radial gradient (reuses theme palette; zero heavy shaders) filling non-region void cleanly.
2. **Region Ground Layer (loaded regions only: active + neighbors):**
   - Draw only regions whose `RegionBounds` intersect the camera's visible world rect (with small padding).
   - Simple procedural ground quad per region (distinct slate cobblestone palette for `city_main`, moss/ashen soil palette for `wilderness_north`), subtle grid/tile lines culled to visible world bounds, plus a soft transition road/threshold strip along the shared `y = -20` seam (`x ∈ [-10, 10]`).
3. **Region Border / Transition Hints:**
   - Soft boundary trim on outer non-shared edges (edges not adjacent to a loaded neighbor); **no hard wall across the shared `y = -20` doorway**.
   - Optional world-space region-name toast when `activeRegionId` changes (localized via `region_city_main` / `region_wilderness_north` in `AppLocale`).
4. **Ground Decals & Interactable Portals:**
   - City plaza circle + existing `_drawHubGatePortal` placed cleanly in `city_main` at `(0, -3.8, 0)` (preserves exact hub landmark).
5. **Culled & Depth-Sorted World Pass (`_SortableDrawable`):**
   - Compute visible world rect from `Camera2D` (`position ± visibleHalfExtents + cullPadding`).
   - Collect only visible `WorldObject` props from loaded regions (`city_main`, `wilderness_north`).
   - Add local player (and future entities/NPCs/dynamic gates) into the same sorted list.
   - Sort ascending by projected ground `y` (see §6).
   - Draw each item via its renderer callback.
6. **Screen Effects & Vignette:** Existing lightweight vignette overlay.

### Future Extensibility (Without Rewrite or Asset Factory)
- Each `WorldObject` carries `kind` + `variant` (data only), and the draw queue only requires `(sortY, draw)`.
- Later milestones can swap individual draw callbacks in `OverworldRenderer` from simple vector shapes → cached `ui.Image` sprite sheets → articulated `ProceduralRig` → custom `FragmentShader` layers without changing `RegionManager`, `Camera2D`, or `WorldDefinition`.

---

## 5. Region Loading & Transition Strategy `[RECOMMENDED]`

**Explicit decision against chunk streaming for M2.5:** `kInitialWorld` has only **2 regions** totaling `40×40 + 80×40 = 4,800` square world units with a small set of static props. Full chunk streaming adds unnecessary complexity right now. Use simple **region-based residency**:

1. **Deterministic Ownership at Shared Boundaries:**
   - Reuse `WorldDefinition.regionForPosition(WorldPosition(x, y))` directly (`city_main` is registered before `wilderness_north`, so `y = -20, x ∈ [-20, 20]` belongs deterministically to `city_main`).
2. **Current-Region Lookup:**
   - `RegionManager.updatePlayerPosition(double x, double y)` resolves `currentRegion`. If `region == null` (e.g., out-of-bounds edge case), retain the last valid `activeRegionId` and log in debug.
3. **Neighbor Awareness & Residency Set:**
   - `loadedRegionIds = {activeRegionId, ...activeRegion.neighborIds}`.
   - With `kInitialWorld`, both `city_main` and `wilderness_north` remain resident while the player is in either (since they are mutual neighbors), **zero hitch on crossing `y = -20`**.
   - When future regions are added (e.g., 3+ hops away), regions outside `{active} ∪ {neighbors}` automatically unload via `onRegionUnloaded(id)` and enter via `onRegionLoaded(id)`.
4. **Overworld Walkable Containment:**
   - Clamp player movement against the **actual union** of loaded `RegionBounds` (if proposed `(nx, ny)` is inside *any* loaded region, allow it; otherwise clamp to the active region's bounds). This prevents walking into the empty inverted-T corners while allowing seamless crossing across `x ∈ [-20, 20]` at `y = -20`.
5. **Transition Event:**
   - When `activeRegionId` changes, `RegionManager` emits a lightweight callback/value (`lastTransition`: `fromId → toId`), letting the UI show a localized non-blocking toast (`region_city_main` / `region_wilderness_north`).

---

## 6. Depth Sorting & Z-Coordinate Strategy `[RECOMMENDED]`

1. **Ground-Plane Sort Key:**
   - Keep sorting by **ground contact `worldY`** (equivalently `proj.project(x, y, 0).dy`, since `center.dy`, `cameraY`, `scale`, and `ySquash` are strictly monotonic across a single frame).
   - For ties (same `y`), break deterministically by **`entityKindPriority` then `id`** so overlapping props never z-fight/flicker between frames.
2. **Height / Z Handling:**
   - `z` affects only **vertical screen lift** (`-z * scale * 0.9`) — **never** the depth-sort key. A tall tree or tower at `y = -5` with `z = 4` is still strictly behind a player at `y = -4, z = 0`.
   - Shadows always render at `z = 0` on the ground layer before elevated body/canopy geometry.
3. **Known Limitation (Documented in M2.4):**
   - `Camera2D.screenToWorldY()` assumes `z = 0`. That is exact for ground-plane hit-testing, movement, and culling bounds. No change needed to `Camera2D` in M2.5.

---

## 7. Android Performance Considerations

Target viewports: **`844×390`** (phone landscape) and **`1280×720`** (tablet landscape).

- **Painter Workload:** Culling ground grid lines and `WorldObject` props against the camera's visible world rect ensures draw count stays proportional to what's on screen, not total world size.
- **Depth Sorting Cost:** Only visible props + active entities enter the sortable list. With small static prop counts per region, Dart `List.sort` takes microseconds. Reuse a pre-allocated `_drawables` list (clear instead of allocating per frame) to reduce GC churn.
- **Allocation & GC Pressure (`R-13` partial):**
  - Pre-allocate/cache `Paint` objects for repetitive grid/ground strokes in `OverworldRenderer`.
  - Cache static `TextPainter` labels (e.g., `'ARISE'` / `'انهض'`) in `DungeonPainter` keyed by locale instead of allocating/laying out every frame (`R-13`).
- **Camera Update Frequency:** Runs once per `Ticker` frame inside `GameController._onTick()`. Pure arithmetic (no allocations). Skipped when paused.
- **RepaintBoundary & Pause Gating (`R-13`):**
  - Wrap `CustomPaint` in `RepaintBoundary` in `game_screen.dart`.
  - Skip `frameTick.value++` when `sim.paused == true` and `sim.shakeIntensity <= 0` so paused screens don't drain Android battery.
- **Measurement Note:** No performance improvement is claimed here. After implementation, benchmark frame timings/jank on an actual Android device (or DevTools profile mode) before citing gains.

---

## 8. Existing Gameplay Compatibility Risks

| Area | Conflict / Risk | Mitigation |
| :--- | :--- | :--- |
| **`GamePhase.hub` movement disabled** | `simulation.dart:747` returns early in `hub`, so player cannot move in the city or walk to `wilderness_north`. | Enable lightweight overworld movement (no enemies/combat/hazards) when in overworld/playable hub, **OR** add `GamePhase.overworld` (`[DECISION]`). |
| **Overworld position lost on dungeon exit** | `enterGate()` / `enterTowerFloor()` overwrite `playerX = 0; playerY = 0;`, and `returnToHub()` doesn't restore the previous position. | Store in-memory `_savedOverworldX`, `_savedOverworldY`, `_savedOverworldRegionId` on dungeon/tower entry and restore them on `returnToHub()` (no save-schema change — persistence is M2.8). |
| **Mobile joystick hidden in hub** | `game_screen.dart:153` mounts `SgJoystick` only during `GamePhase.inDungeon`. | Show `SgJoystick` in the playable overworld phase too (when not paused and no modal is open), while keeping combat skill buttons dungeon-only. |
| **Dungeon & Tower rendering regression** | `DungeonPainter` currently computes inline camera & floor. | Keep the entire dungeon/tower draw path intact; only replace inline `camX/camY/baseScale` with the `Camera2D` snapshot (snapped/clamped to dungeon bounds). |
| **Existing tests (`83/83` / `125/125`)** | `widget_test.dart` and `layout_audit_test.dart` expect Hub UI buttons, Hub Gate portal, and Arabic RTL layout immediately after `TitleScreen`. | Keep all existing Hub HUD buttons, modals, and the `city_main` Gate portal at `(0, -3.8, 0)` in their expected places. |
| **Save schema stability** | M2.5 must NOT change save schemas. | Zero changes to `exportSaveJson()`, `importSaveJson()`, or `SaveStore`. |
| **Localization keys missing** | `region_city_main` and `region_wilderness_north` are absent in `AppLocale`. | Add both AR and EN strings before displaying any region name toast/HUD chip. |

---

## 9. Proposed Implementation Sequence (Small, Verifiable Sub-Steps)

Each step should compile, pass `flutter analyze`, and pass `flutter test` before moving to the next:

1. **Step 1 — Camera2D Minimal Mutators & Localization Keys**
   - Add `setViewport`, `setBounds`, `setProjectionScale`, `snapTo` to `lib/core/camera/camera2d.dart` (preserving all existing safety guards & M2.4 tests).
   - Add `region_city_main` and `region_wilderness_north` (AR + EN) to `lib/core/i18n/app_locale.dart`.
2. **Step 2 — Pure-Dart Region Manager & Minimal World Content**
   - Add `lib/core/models/world_object.dart` (`WorldObjectKind`, `WorldObject`, `WorldRegionData`).
   - Add `lib/core/models/world_content.dart` (minimal deterministic static props for `city_main` and `wilderness_north`).
   - Add `lib/core/systems/region_manager.dart` (active/neighbor loading, boundary ownership, inverted-T walkable clamping, transition callback).
3. **Step 3 — Simulation Overworld Movement & Dungeon Return State**
   - Enable overworld movement (no enemies/combat/hazards) in `GameSimulation.tick()`.
   - Preserve in-memory overworld `(x, y, regionId)` across `enterGate()` / `enterTowerFloor()` → `returnToHub()`.
   - Do **not** touch save serialization.
4. **Step 4 — Camera2D Integration in `GameController` + Pause Repaint Gating (`R-13`)**
   - Own `Camera2D` in `GameController`.
   - Update camera target/lerp in `_onTick()`.
   - Add `updateViewport(width, height, scale)` called from `GameScreen`'s `LayoutBuilder`.
   - Gate `frameTick.value++` when paused (no active shake).
   - Wrap `CustomPaint` in `RepaintBoundary`.
5. **Step 5 — `OverworldRenderer` + `DungeonPainter` Integration + `TextPainter` Cache (`R-13`)**
   - Create `lib/engine/overworld_renderer.dart` (ground quads, seam road, outer mist, viewport culling, deterministic depth-sorted `WorldObject` + player draw queue).
   - Wire `DungeonPainter` to consume `Camera2D` snapshot in both dungeon and overworld modes.
   - Cache static `TextPainter` label for `'ARISE'` / `'انهض'`.
6. **Step 6 — Mobile Joystick in Overworld + Minimal Region Indicator**
   - Enable `SgJoystick` in the overworld (modals closed, unpaused).
   - Show a slim, localized top-edge region indicator / transition toast (`region_city_main` / `region_wilderness_north`) respecting `SafeArea` & RTL.
7. **Step 7 — Full Verification & Documentation Update**
   - Run `flutter analyze`, `dart analyze server/coop_server.dart`, `flutter test`.
   - Build Android debug APK (note `R-18` fallback flag if needed).
   - Update `gdd/COMPASS.md`, `gdd/01_WORLD_STORY_AND_CODEX.md`, `audit/TECHNICAL_RISKS.md`, and add `audit/MILESTONE_2_5_REPORT.md`.
   - On-device Android check marked `Pending` until explicitly authorized/run.

---

## 10. Proposed Tests & Acceptance Criteria per Sub-Step

| Step | Tests to Add | Acceptance Criteria |
| :--- | :--- | :--- |
| **Step 1** | Unit tests in `test/milestone2_5_test.dart` for `setViewport`/`setBounds`/`snapTo` with valid, reversed, and non-finite inputs. | Mutators preserve M2.4 invariants; existing 23 M2.4 tests still pass; AR/EN keys return non-empty strings. |
| **Step 2** | Unit tests for `RegionManager`: boundary `y = -20` ownership (`city_main` wins), neighbor residency (`{city_main, wilderness_north}`), transition event on crossing `y = -20`, clamping against inverted-T void corners (`(-30, 0)` blocked, `(0, -25)` allowed). | Zero ambiguous ownership, zero void escape, deterministic prop IDs. |
| **Step 3** | Simulation tests: moving in overworld updates `(playerX, playerY)` and `regionId`; entering Gate/Tower resets dungeon coords to `(0, 0)` and exiting restores prior overworld `(playerX, playerY, regionId)`. | Dungeon/tower combat untouched; save JSON byte-identical to pre-M2.5 schema. |
| **Step 4** | Controller/widget tests: `Camera2D` smoothly tracks player across ticks; paused state stops unnecessary `frameTick` increments; viewport update changes `_visibleHalfExtents` cleanly. | Zero crashes on resize/pause; `RepaintBoundary` wraps canvas. |
| **Step 5** | Render smoke + culling unit tests: objects outside camera rect culled; depth sort deterministic on Y ties; Z height does not change sort order. | No exceptions rendering `city_main`, seam `y = -20`, `wilderness_north`, or dungeon/tower. |
| **Step 6** | Layout audit tests at `844×390` and `1280×720` in both AR RTL and EN LTR. | Zero overflows; `SgJoystick` visible & responsive in overworld; modals still work cleanly. |
| **Step 7** | Full suite + `flutter analyze` + Android debug APK build. | 0 analyzer issues, 100% tests passing, APK build succeeds. |

---

## 11. Risks & Mitigations

| Risk | Severity | Mitigation |
| :--- | :---: | :--- |
| **Inverted-T void corners** (`x ∉ [-20, 20], y > -20`) visible or walkable | High | Enforce union-of-regions walkable clamp in `RegionManager`; paint subtle distant mist/abyss outside region quads. |
| **Camera snap/jump on dungeon ↔ overworld switch** | Medium | Call `camera.snapTo(...)` explicitly during phase transitions, smooth lerp only within continuous movement. |
| **Breaking existing Hub UX/tests** | High | Preserve all existing Hub HUD buttons, modals, and Gate portal position `(0, -3.8, 0)`. |
| **Performance drop from overworld draw count** | Medium | Viewport culling + reused drawable list + `RepaintBoundary` + pause gating. Profile on Android before claiming gains. |
| **`R-18` Kotlin incremental cache failure on build** | Medium | Use documented fallback `.\android\gradlew.bat -p android :app:assembleDebug "-Pkotlin.incremental=false"` if default build fails. |
| **Scope creep into M2.6–M2.8** | High | Strictly exclude dynamic gates, enemies/spawning, NPCs, quests, economy, and save schema changes. |

---

## 12. Explicit List of Files Expected to Change (in Phase B)

### New Files
- `lib/core/models/world_object.dart`
- `lib/core/models/world_content.dart`
- `lib/core/systems/region_manager.dart`
- `lib/engine/overworld_renderer.dart`
- `test/milestone2_5_test.dart`
- `audit/MILESTONE_2_5_REPORT.md` *(at Phase B completion)*

### Modified Files
- `lib/core/camera/camera2d.dart` *(minimal mutators only)*
- `lib/core/i18n/app_locale.dart` *(add `region_city_main`, `region_wilderness_north` AR/EN)*
- `lib/core/systems/simulation.dart` *(overworld movement + in-memory return position)*
- `lib/engine/game_controller.dart` *(own & tick `Camera2D`, pause repaint gating, `updateViewport`)*
- `lib/engine/dungeon_painter.dart` *(consume `Camera2D` snapshot, route overworld renderer, cache static `'ARISE'` `TextPainter`)*
- `lib/ui/game_screen.dart` *(`LayoutBuilder` viewport hook, `RepaintBoundary`, `SgJoystick` in overworld, slim region indicator)*
- `test/layout_audit_test.dart` *(add EN LTR / overworld checks if approved)*
- `gdd/COMPASS.md`, `gdd/01_WORLD_STORY_AND_CODEX.md`, `audit/TECHNICAL_RISKS.md` *(living docs after implementation)*

---

## 13. Explicit List of Files & Systems That Must Remain Untouched

- `lib/engine/iso_projection.dart` *(keep exact projection formula & `ySquash = 0.66`)*
- `lib/engine/procedural_rig.dart` *(reuse as-is)*
- `lib/core/systems/dungeon_generator.dart` *(keep `DungeonLayout` separate from overworld)*
- `lib/core/models/world.dart` *(keep `kInitialWorld` regions and stable IDs intact — no new regions)*
- `lib/engine/save_store.dart`, `save_store_io.dart`, `save_store_stub.dart` *(M2.8 handles persistence)*
- `lib/ui/save_recovery.dart` *(already implemented & tested)*
- `lib/ui/sg_joystick.dart` *(reuse as-is)*
- `lib/engine/ws_transport*.dart`, `server/coop_server.dart` *(no networking/multiplayer changes)*
- `lib/ui/character_panel.dart`, `forge_panel.dart`, `shop_panel.dart`, `quest_panel.dart`, `gate_select_screen.dart`, `settings_panel.dart`, `title_screen.dart`
- `windows/`, `web/` *(inactive future targets per `AGENTS.md`)*
- All historical milestone reports in `audit/`

---

## 14. Decisions Required Before Phase B Implementation `[DECISION]`

1. **Overworld Phase Model:** Reuse **`GamePhase.hub`** as the playable overworld (safest for existing tests and UI conditions), **OR** add a new **`GamePhase.overworld`** enum value?
2. **Camera Bounds at Inverted-T Seam:** Use the **`kInitialWorld` bounding box + dark horizon mist** outside region polygons (smooth crossing across `y = -20`, recommended), **OR** clamp strictly inside each region's own bounds (may shift slightly on crossing)?
3. **Minimal Overworld Visuals:** Confirm whether simple procedural dark-fantasy silhouettes (slate plaza, road, trees, rocks, building blocks, Gate portal) are acceptable for M2.5, with painted/sprite art deferred to a later visual milestone.
4. **R-13 Bundling:** Confirm including **pause repaint gating**, **`RepaintBoundary`**, and **static `TextPainter` caching** in M2.5 (as referenced in `COMPASS.md` and `MILESTONE_2_4_CLOSURE_REVIEW.md`).

---

**STOP — Phase A read-only plan complete. Awaiting approval before Phase B implementation.**
