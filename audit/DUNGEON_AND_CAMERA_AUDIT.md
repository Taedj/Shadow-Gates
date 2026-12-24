# DUNGEON_AND_CAMERA_AUDIT.md — Shadow Gates

> Covers `lib/core/systems/dungeon_generator.dart`, `lib/engine/iso_projection.dart`, `lib/engine/dungeon_painter.dart`, and arena/wave/hazard/node spawning inside `lib/core/systems/simulation.dart`.

---

## 1. Dungeon / Arena Generation (`DungeonGenerator.generate`)
- **Geometry:** Single **rectangular room** per Gate/Floor — **no corridors, no multi-room connectivity, no doors, no fog-of-war, no walls (only a glowing border line and a `26px` extruded front slab)**.
- **Dimensions:**
  - Standard ranks (`e`, `d`, `c`, `b`, `a`): `halfWidth = 10.0`, `halfHeight = 8.5` (total `20 × 17` world units).
  - Special ranks (`s`, `red`): `halfWidth = 11.5`, `halfHeight = 9.5` (total `23 × 19` world units).
- **Seeded Determinism:** Accepts optional `seed` (defaults to `DateTime.now().microsecondsSinceEpoch`). Only pillar jitter (`±0.4` X, `±0.35` Y) and pillar height (`2.2..3.1`) vary by seed.
- **Pillar Placement:**
  - 4 base pillars at `(±0.48*halfW, ±0.42*halfH)`, radius `0.72`.
  - Ranks `b`, `a`, `s`, `red` add 2 center-side pillars at `(±0.22*halfW, 0)`, radius `0.62`.
  - **Bug/Gap:** Pillars are never checked against spawn points for hazards, resource nodes, or enemies (enemies and nodes can overlap a pillar center at spawn; only movement resolves them outward later).

---

## 2. Camera Implementation
Located inline inside `DungeonPainter.paint()`:
```dart
final center = Offset(size.width * 0.5, size.height * 0.54);
final baseScale = min(size.width / 23.0, size.height / 15.0).clamp(24.0, 56.0);
final camX = sim.phase == GamePhase.inDungeon ? sim.playerX * 0.35 : 0.0;
final camY = sim.phase == GamePhase.inDungeon ? sim.playerY * 0.35 : 0.0;
```
- **Model:** **Fixed-zoom partial-follow camera** (`35%` of player offset) with sinusoidal screen shake (`sin(worldTime * 80) * shakeIntensity`).
- **Missing Camera Features:**
  - No dedicated `Camera2D` class.
  - No smooth lerp/spring damping (snaps directly to `player * 0.35`, though shake masks tiny jumps).
  - No bounds clamping (at extreme aspect ratios like `19.5:9` phones vs `4:3` tablets, arena edges can either show large empty margins or clip slightly).
  - No dynamic zoom (e.g., Boss intro zoom-out, Hub close-up).
  - No directional look-ahead in facing/aim direction.
  - No `screenToWorld()` coordinate inversion for mouse/touch targeting.

---

## 3. Collision & Physics
- **World Bounds:** Simple axis-aligned clamp (`halfWidth - radius - 0.2`, `halfHeight - radius - 0.2`).
- **Pillar Collisions:** Circle-vs-circle push-out (`_resolveBoundsAndPillars`).
- **Missing Physics / Collisions:**
  - **No enemy-vs-enemy separation:** Multiple enemies chasing the player collapse into the exact same `(x, y)` coordinate and render stacked on top of each other.
  - **No projectile-vs-pillar collision:** Bolts/daggers pass straight through solid stone pillars!
  - **No shadow-vs-shadow separation:** Orbiting or attacking shadows stack on top of each other.
  - **No dash wall-stop / pillar-slide feel optimization** (dash steps at full speed and clamps hard at the end of each frame).

---

## 4. Enemy Spawning & Wave Progression
### Standard Gates (`enterGate`)
- **Total Waves:** `3` (`e`–`a`) or `4` (`s`, `red`).
- **Wave Count:** Normal wave = `4 + currentWave + (rank.index ~/ 2)`; Boss wave = `3` normal foes + `1` Boss at `(0, -halfHeight + 2.5)`.
- **Spawn Ring:** Evenly spaced angles around `(0, 0)` at distance `5.2..8.0` units.
- **Wave Composition (`_pickEnemyKind`):**
  - If `rank >= B` and `r < 0.25`: `frostElf`
  - Else if `r < 0.25 + wave * 0.06`: `brute`
  - Else if `r < 0.56`: `archer`
  - Else: `goblin`
- **Gap:** Enemy pool is **identical** across `E`, `D`, `C`, `A`, `S`, and `RED` except for `frostElf` appearing at `B+`. Gate biomes do not have unique creature rosters yet.
- **Gap:** Wave spawns instantaneously with particles only (no spawn telegraph/portal warning, so an enemy can spawn right on top of a player standing near the edge).

### Infinite Abyss Tower (`enterTowerFloor`)
- **Single wave per floor** (`3 + min(6, floor ~/ 2)` enemies, Boss on every `floor % 5 == 0`).
- **Subtle Bug:** `_pickEnemyKind(1)` checks `layout.rank.index >= GateRank.b.index`, so `frostElf` only appears on floors `6+` (where `currentRank` jumps from `C` to `A`!). Floors `1–2` use `E`, `3–5` use `C`, `6–9` use `A`, `10–14` use `S`, `15+` use `RED`.

---

## 5. Biome Hazards & Resource Node Spawning
- **Hazards:**
  - `D`: 3× `web` (`r = 1.65`, slows player to `0.58×` speed).
  - `B`: 3× `frost` (`r = 1.45`, damages every `1.35s`).
  - `A` / `S` / `RED`: 3–4× `abyssFire` (`r = 1.45`, damages every `0.95s`).
  - `E` and `C`: **no hazards**.
  - **Gap:** Hazards do not affect enemies or shadows, and never check overlap with pillars or the player's starting position `(0, 0)`.
- **Resource Nodes:**
  - Always spawns `4` nodes per Gate/Floor at radius `3.2..6.2`.
  - Auto-collected when player walks within `1.15m` — even when `AUTO` is running or mid-dash.
  - **Gap:** Resource nodes are not checked for overlap with hazards or pillars.
