# WORLD ARCHITECTURE AUDIT — Shadow Gates

Date: 2026-12-25
Scope: Audit only. No application code changes.

## 1. Verified current architecture

- No tilemap/room graph/map asset. World is a flat continuous arena + entity lists, described by `DungeonLayout` (lib/core/systems/dungeon_generator.dart:6-22): rank, halfWidth, halfHeight, pillars, totalWaves, seed.
- Live world is `GameSimulation` (lib/core/systems/simulation.dart:16-2757) owning phase/rank/layout/wave, player, progression/economy, all entity lists.
- Coordinates are continuous double x/y (world units), z for height. Distances Euclidean, angles radians.
- `IsoProjection` (lib/engine/iso_projection.dart:5-24): sx = center.x + (x-cameraX)*scale; sy = center.y + (y-cameraY)*scale*0.66 - z*scale*0.9; ySquash 0.66.
- Painter (lib/engine/dungeon_painter.dart:22-37): canvas center, scale min(W/23,H/15) clamped 24..56, camera = player*0.35 in dungeon, sinusoidal shake. Floor quad from ±half extents.
- Arena half-extents from DungeonGenerator: E-D-A 10x8.5, S/RED 11.5x9.5. Body collision bounds [-half+radius+0.2, half-radius-0.2] (simulation.dart:2722-2742). Pillars solid circles with push-out.
- No entity-entity collision. Contact detection radius-based.
- Gate ranks E/D/C/B/A/S/RED with difficulty/recommended level/key cost (enums.dart:2-38). enterGate charges key, regenerates layout, resets player (0,0), spawns wave. Tower floors map to ranks; boss every 5 floors.
- Save is hub/profile snapshot (save_store.dart, simulation.dart:2006-2076). Not persisted: rank, phase, layout/seed, wave, worldTime, player position/velocity, co-op peers, active enemies/projectiles, inTowerMode, last-run loot. Shadows repositioned near player on next entry.
- Transport: GameCommand envelope (commands.dart:5-104) with playerId, dx/dy, skill etc. LocalLoopbackTransport applies locally. CoopTransport (ws_transport.dart) also sends over WebSocket. Server coop_server.dart is a relay, not authoritative.
- UI: GameScreen owns controller + ticker; keyboard and mobile joystick (now SgJoystick) send move commands. Many UI actions mutate simulation directly (documented in CURRENT_ARCHITECTURE.md).

## 2. Answers to technical questions

1. Current world represents a single flat arena per gate/tower floor with entity lists; hub reuses default E layout.
2. Not directly: fixed small arenas (20x17 or 23x19). Large city/open territories require new world representation beyond current arenas.
3. Coordinate system (continuous double x/y) is suitable for larger maps in principle; projection uses camera offset and scale, so extensible with chunking.
4. Boundaries are fixed per layout (halfWidth/halfHeight) and soft-clamped; not designed for streaming/extensible regions.
5. Terrain/objects partially data-driven: DungeonLayout + pillars + entity spawn configs; but no tilemap/chunk data.
6. No regions/chunks currently; would need new world layer.
7. City + wilderness coexistence requires new world/region system; current hub is just a phase in same arena.
8. Dynamic gates could be represented as world objects/entities with position + rank; currently gates are menu-driven (enterGate), not world-placed.
9. Dungeon instances are already isolated per enterGate call (regenerates layout, clears entities); suitable model for single-player instances.
10. Tower floors represented by integer floor + rank mapping; arena reused; progression stored (currentTowerFloor/bestTowerFloor).
11. Save persists profile/economy/progression but not position/world state; would need extend save schema (carefully, backward compatible).
12. Useful for future multiplayer: GameCommand envelope, playerId, LocalLoopbackTransport abstraction, CoopTransport interface, entity IDs, server relay patterns.
13. Unnecessary complexity: server non-authoritative relay, client-side simulation, remote movement scaling, shared boss HP separate from local, direct UI mutations bypassing commands.

## 3. Recommended architecture (single-player first)

- Keep simulation pure Dart and separate from rendering/UI (already mostly).
- Introduce a World/Region/Chunk data layer only when needed; start with a single main city + surrounding regions using coordinate-based entities and camera streaming.
- Do not implement full chunking until performance demands; simpler region-based loading first.
- Preserve command envelope and stable IDs for future multiplayer.
- Isolate dungeon instances as separate layouts (already pattern).
- Keep save backward compatible; add optional fields for world position/region.

## 4. Missing capabilities
- Large open world representation, regions/chunks, terrain data, world objects, city NPC services, dynamic gate placement, persistent world state in save, collision beyond pillars, streaming/render culling.

## 5. Risks
- R-05 large files; no camera system (R-13 planned); performance of rendering large worlds; save schema migration.

## 6. Proposed milestones (not implemented)
- M2.3: Camera system (R-13).
- M2.4: World data model (regions/chunks) + city hub prototype.
- M2.5: Open territory streaming + dynamic gates.
- M2.6: Dungeon instance polish + tower.
- M2.7: Save world state + backward compat.

## 7. Dependencies
- Camera (R-13) before large world; rendering culling; save schema; command fidelity (R-14).

Verified vs recommended clearly separated above.
