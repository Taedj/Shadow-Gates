# COLLISION_STUDIO_MASTER_PLAN.md — Shadow Gates Game Builder v4

> **Date:** `2026-12-27`  
> **Scope:** Full design & architecture plan to upgrade the **Collision & Zone Studio** in the hosted GitHub Game Builder (`tool/world_editor/` → `.publish/Shadow-Gates/docs/`) and matching Android runtime (`lib/core/models/solid_zone.dart`, `world_map_patch.dart`, `simulation.dart`).  
> **Status:** Planning document (**no source code modified yet**).

---

## 1. Current Verified Gaps (Source Inspection)

1. **Circle has only 2 handles (center + right):** Cannot stretch into an ellipse/oval (`radiusX` / `radiusY`) or adjust perimeter precisely to match 2.5D painted geometry (`builder.js:350-356`, `solid_zone.dart:10`).
2. **Line tool stops after 2 points:** Only creates a single `[start, end]` segment (`builder.js:615`). Cannot click-chain continuous multi-node walls/boundaries (`P1 → P2 → P3 → ...`) or insert/delete nodes.
3. **No Interior / Exterior Containment Mode:** Every `SolidZone` in `solid_zone.dart` only blocks **entering** (`covers(x,y) == true`). You cannot draw a closed shape and say **"Keep the player INSIDE this shape"** (to trace the exact painted city island cliff, bridge, or courtyard!).
4. **No Hollow vs Filled toggle on closed shapes:** Polygons are always filled; ellipses/circles are always filled. No way to toggle a closed ring/perimeter as **border-only (hollow wall)** vs **filled solid**.
5. **Limited Studio Controls:** Missing zone names, color-coded tags (`solid`, `walkable_bound`, `no_combat`, `trigger`, `spawn_zone`), lock/hide toggles, numeric X/Y/RX/RY/rotation inputs, duplicate/mirror/flip, node insert/delete, snap-to-node, and live player-footprint preview.

---

## 2. Upgraded Data Model — Game Builder Schema v4 (100% Backward Compatible)

Existing `schemaVersion: 1, 2, 3` packages continue to load unchanged (missing fields default to current behavior: `fill: true`, `side: 'interior'`, `role: 'solid'`, `rotation: 0`).

### New Shape Types & Properties on `SolidZone`
```json
{
  "id": "city_island_boundary",
  "name": "Main City Walkable Edge",
  "type": "ellipse",          // circle | ellipse | wall | polygon
  "role": "boundary",         // solid | boundary | no_combat | safe_zone | trigger | spawn_zone
  "fill": false,              // true = filled area, false = hollow outline wall
  "side": "exterior",         // interior = block inside | exterior = block outside (keep player in!)
  "points": [[0, 0]],         // center for circle/ellipse; ordered vertices for wall/polygon
  "radius": 28,               // radiusX (or wall half-width)
  "radiusY": 24,              // optional; enables true ellipse shaping in 2.5D
  "rotation": 0,              // degrees, optional
  "objectId": null,           // optional prop attachment (follows prop move/scale)
  "enabled": true,
  "locked": false,            // editor-only: prevent accidental dragging
  "visible": true,            // editor-only: show/hide layer
  "color": "#38bdf8"          // editor-only tint override
}
```

### Exact Meaning of `fill` × `side`
| Shape Configuration | Behavior in Game & Test-Walk | Best Use Case |
| :--- | :--- | :--- |
| **`fill: true` + `side: "interior"`** | Player **cannot enter** the shape (pushes out) | Fountain, guild hall, rock, pillar, tree trunk |
| **`fill: false` + `side: "interior"`** | Player **slides along the border** from either side (hollow ring/fence of width `radius`) | Circular arena rim, courtyard fence, moat border |
| **`fill: true` / `false` + `side: "exterior"`** | Player **MUST stay inside** the shape (blocks exiting!) | Exact painted `city_main` island edge, `wilderness_north` clearing, dungeon room |

---

## 3. Shape Editing & Node Tools (Studio-Grade Precision)

### 3.1 Circle & Ellipse Control Points (8 Handles!)
Instead of just center + 1 right handle:
- **Center handle (`⊕`):** Drag to move the whole shape.
- **4 Cardinal handles (`N`, `S`, `E`, `W`):** Drag independently to adjust **`radiusX`** and **`radiusY`** (turn any circle into a perfect 2.5D ellipse/oval).
- **4 Diagonal handles (`NE`, `NW`, `SE`, `SW`):** Drag to **uniformly scale** preserving aspect ratio (`Shift` locks perfect circle).
- **Rotation stem handle:** Drag above North handle to rotate freely (`Shift` snaps to `15°` increments).
- **Optional Outline Smoothness:** Live dashed inner/outer clearance ring showing the exact **hunter collision radius (`0.36` units)**.

### 3.2 Continuous Polyline / Multi-Node Line Tool (`Nodes`)
- **Click-to-Chain Mode:**
  - Click `P1` → Click `P2` → Click `P3` → Click `P4`... with a live rubber-band preview line showing **segment length** and **angle**.
  - **Click first node (`P1`)** → automatically closes into a **Polygon** (filled or hollow, interior or exterior!).
  - **`Enter` or Double-Click** → finishes as an **open multi-segment wall**.
  - **`Backspace` / `Delete`** while drawing → removes only the **last placed node** (no restarting from scratch!).
  - **`Esc`** → cancels current segment safely.
- **Post-Draw Node Editing (Works on ALL Walls & Polygons):**
  - **Drag any node** to reshape.
  - **Click any `+` midpoint ghost handle** on an edge to **insert a new node** right between two existing vertices.
  - **Alt-Click or Right-Click any node** to **delete that node** (enforces ≥2 for walls, ≥3 for polygons).
  - **Toggle Open ↔ Closed** button in Inspector converts any wall into a polygon or back in one click.
  - **Smooth / Simplify button** reduces noisy freehand pen strokes into clean minimal nodes (Ramer–Douglas–Peucker algorithm) for tiny JSON payloads & fast Android physics!

---

## 4. Full Studio Customization Panel (Right Inspector)

When any zone is selected:
- **Identity:** Editable Name, Role dropdown (`Solid`, `Walkable Boundary`, `No Combat`, `Trigger`, `Spawn Zone`), Color swatch.
- **Fill & Containment Controls:**
  - Toggle: **`Filled`** vs **`Hollow Outline`**
  - Segmented selector: **`Block Interior`** vs **`Block Exterior (Keep Inside)`**
  - Thickness slider for hollow outlines & walls.
- **Transform (Numeric Studio Inputs):**
  - `Center X`, `Center Y`
  - `Scale %` (uniform live scaling slider + quick `0.5× / 1× / 2×`)
  - `Radius X`, `Radius Y` (for Circle/Ellipse) or `Width / Height` bounding box resize (for Polygon/Wall)
  - `Rotation °` (`0..360`)
  - Quick buttons: **`Flip H`**, **`Flip V`**, **`Duplicate`**, **`Center on Map`**, **`Snap Nodes to Grid`**, **`Convert to Polygon`**.
- **Layer List (Left Sidebar):**
  - Grouped by role (`Boundaries`, `Solids`, `Zones`).
  - Per-row **👁 Show/Hide**, **🔒 Lock/Unlock**, **Duplicate**, **Delete**, and **Reorder** (drag or up/down arrows).
- **Snapping & Precision Guides:**
  - **Snap to Grid** (`0.25`, `0.5`, `1.0` units)
  - **Snap to Node** (magnetic snap to existing vertices of other shapes so walls join seamlessly with zero gaps!)
  - **Snap to 45°/90° Angles** (hold `Shift` while placing line nodes)
  - **Overlay Opacity slider** (fade painted map or zones so you can trace walls over `city_main_bg.png` pixel-accurately)
  - **Live Clear/Blocked Heatmap preview** when toggling **Test Walk** (player circle turns green inside legal space, red on collision).

---

## 5. Creative Proposals & Enhancements Tailored to Shadow Gates

1. **One-Click "Auto-Fit Painted City Island" Template:** A single button in Collision mode generates an editable 8-handle ellipse `boundary` (`side: "exterior"`) pre-aligned to `city_main_bg.png` — then you tweak the handles around the guild hall & forge in seconds.
2. **Zone-Based Trigger System (Foundation for Quests & Doors):** Tagging a polygon with `role: "trigger"` + `action` (`open_gates`, `enter_wilderness`, `show_story`, `heal_fountain`) lets future updates place healing fountains or quest ambushes with zero APK rebuild.
3. **Monster Spawn Regions (`role: "spawn_zone"`):** Draw exact ellipses/polygons in `wilderness_north` where roaming `spider`, `wolf`, or `goblin` packs patrol (keeping them out of safe paths!).
4. **Live `Test Walk` Upgrade:** Show the **exact hunter circle (`r=0.36`)**, arrow-key & joystick-like drag movement, **sliding physics matching Android**, **dash i-frame/clearance test**, and a **"Test All Spawns"** button that immediately flags any blocked spawn point in red.
5. **Dual-Side Preview Overlay:** Visually hatch **blocked areas** with diagonal stripes (inside for `interior`, dimmed outer vignette for `exterior`) so there is zero guesswork about where the player can walk.
6. **JSON Budget Meter:** Live `KB / 64 KB` bar in the bottom status strip (plus one-click **Simplify Nodes** if you trace complex shapes).

---

## 6. Phased Implementation Plan (Clean & Low Risk)

| Phase | Scope | Files |
| :---: | :--- | :--- |
| **CS-1** | **Multi-Node Line Tool + 8-Handle Circle/Ellipse** (cardinal RX/RY, diagonal scale, rotation, midpoint `+` insert, delete node, click-first-to-close) | `tool/world_editor/builder.js`, `index.html`, `editor.css` |
| **CS-2** | **Fill vs Hollow + Interior vs Exterior Containment + Role/Layers** (hatched visual preview, Lock/Hide/Duplicate/Opacity, Snap-to-Node, Shift angle snap) | `tool/world_editor/builder.js`, `index.html`, `editor.css` |
| **CS-3** | **Android Runtime Schema v4 Support** (ellipse math, hollow rings, `side: 'exterior'` containment in `SolidZone` + `moveAroundSolids`, `WorldMapPatch` parser accepting v1–v4) | `lib/core/models/solid_zone.dart`, `lib/core/models/world_map_patch.dart`, `test/world_editor_test.dart` |
| **CS-4** | **Studio Polish & Presets** (Auto-Fit City Island boundary, Simplify Pen strokes, Transform/Flip/Scale panel, Spawn & Trigger zones, KB budget meter) | `tool/world_editor/builder.js`, `.publish/Shadow-Gates/docs/*` |

---

**Ready to build!** Say **`go CS-1`** (or **`go all`** to execute CS-1 → CS-3 step by step with tests).
