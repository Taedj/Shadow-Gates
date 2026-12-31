# World map and travel contract v1

**Tower · Private world 7** · Create a combat map with **Scene → + Dungeon map**. Position `start`, 1–12 enemy spawns and a distinct boss spawn. In **Waves → Abyss Tower → Scene arena**, select the map, check the enemy points and choose the boss. The engine stores `arena.mapId`, `arena.enemySpawns` and `arena.bossSpawnId`. Keep every point distinct, reachable directly from start and clear of collision and safe zones. Packs cycle through the selected points. Scene props, art, weather, collision and terrain apply. The offline package rejects missing or obstructed arenas. Independently loaded engine data uses the generated layout until a valid map is available at entry. [Chamber of the Lens](../test/fixtures/solo_campaign/content/maps/world.json)

**Sahara · Private world 6** · Travel north from Shadow Forest’s salt road to the caravan stop. Both the stop and the west shelter use active no-combat zones. The B replacement sits at (−35, 5), outside the shelter. The A replacement sits at (−6, −36). Both destinations remain walkable when both caravan shortcuts are hidden. Keep all Gate spawns and guide landings on combat-enabled ground. [Layout](../test/fixtures/solo_campaign/content/maps/world.json)

**Build 17 · Roaming Gates** · Place at least two distinct overworld spawns for a roaming rank. Keep Gate centers more than four units apart and clear of doors and obstacles. A guide landing defaults to the Gate spawn and must have a clear path within two units. Keep the walking route available when all quest shortcuts are hidden. The forest ferry and bridge demonstrate same-map travel to different banks. Check the Gate preview, then clear a dungeon and verify the return point and the next entrance separately. [Private world](../test/fixtures/solo_campaign/content/maps/world.json)

**Build 17 · Private dungeons** · **Scene → + Dungeon map** creates a schema 6 combat map with seven named spawns. Keep `start` safe. Private maps use the entrance and exit assigned in **Waves**. Ordinary travel links, map events, NPCs and camps use overworld maps. Duplicating a private map copies its terrain, props, spawn points and solids under a new ID. Each required step needs a clear straight walk from the preceding one. Check the detour from the checkpoint. Export world and engine together into an isolated development bundle. [Example](../test/fixtures/solo_campaign/content/maps/world.json)

**Build 16 · Collision and terrain** · Collision → Attach to → Share hitbox creates a stable `templateId` on a solid. Scene → object → Attach shared hitbox links another placement, including on another map. The local coordinates and radii must agree across copies. Changing the shape updates all placements in one undo step. Detach a copy for local changes. Transformations follow the existing ground anchor and scale. Removing a placement retains the other copies.

Use a filled circle, ellipse or polygon with Role → Terrain mask. The last mask under the player's center determines the walking and dash speed multiplier. Mud gives 0.55×, ice 1.35× and grass 1×. Effective map speed is clamped to 0.1–5×. Masks require schema 6 and build 16 or later through debug import or a compatible development bundle. The standard publish guard protects older clients.

Maps with 32 or more active zones keep compact coordinates locally and expand geometry by 16-unit cell. Up to 12 expanded cells stay cached per map. Bounds include the whole shape, and movement checks the complete sweep across seams. This is an internal runtime optimization. The validated world still downloads as one file within 64 KiB. [Tests](../test/world_editor_test.dart)

**Build 16 · Optional shortcuts** · Story can link an enabled quest to a Scene door. The delivery validator removes every such shortcut from its reachability check and requires another path from each source to its destination. A mismatched world and engine keep travel available. The internal Android renderer indexes lists of at least 32 props by 16-unit cells to reduce per-frame work. Each cell includes art overhangs and updates after media changes. Authored map coordinates use the same format.

The first M2.6 prototype uses compiled Dart definitions in [world_map.dart](../lib/core/models/world_map.dart). The JSON example documents the underlying world. The [Game Builder exchange](#game-builder-exchange-v3) supplies map dimensions, objects, spawns, solids, artwork and map rules for the debug game.

## Map data

| Field | Rule |
| --- | --- |
| `schemaVersion` | Positive integer. The first reader accepts version 1. |
| `start` | References a map and a spawn point on that map. |
| `maps` | Each map has a stable ID, a localized name key and finite local bounds. X increases east and Y south. Rectangles use `[minX, minY, maxX, maxY]` in world units. Positions use `[x, y]`. |
| `walkBounds` | First prototype uses one walkable rectangle per map, contained within the camera bounds. Simulation owns movement limits. Map dimensions are independent, so two maps may use the same local coordinates. |
| `spawnPoints` | Stable IDs scoped to the map. Their positions must lie inside walkable space and outside travel interaction circles. |
| `travelDoors` | A map-local ID, position, positive interaction radius and target map/spawn pair. Each direction has its own door. `objectId` links a door to its placed visual object. |
| `minimap` | Uses the map bounds, travel-door positions and designated landmarks. Each landmark has a stable local ID, a localized label key and a discovery policy. `always` markers appear immediately. `discovered` markers become visible on entering their discovery radius and stay visible for the session. |
| `visuals` | Optional references by stable asset ID. Missing visual assets use the corresponding procedural representation. These references carry no movement or collision rules. |
| `paths` | Ordered polylines of local coordinates for the ground and minimap. Each path has at least two points. |

The existing map IDs and localization keys carry forward. Placed objects may reference visual assets independently of their world positions. Camera projection stays 2.5D and uses the active map's coordinate space.

## Travel behavior

1. Only the active map supplies walk bounds, camera bounds, props and minimap data. Walking into any edge stops movement at that map's limit.
2. Within a travel door's circle, the HUD offers an icon-only interaction with an AR/EN accessible label. The simulation checks the current map, selected door, distance and target before changing the active map. The central dungeon portal keeps its own interaction.
3. A successful transfer commits the target map and spawn together, clears held movement and velocity, and snaps the camera to the arrival. The HUD and minimap switch with the map. Repeated input during the transfer is ignored. Invalid travel leaves the player on the source map.
4. The prototype keeps map position and dungeon/Tower return points in the session. A return from an instance restores its originating map and coordinates. A fresh session using an existing v1 save starts in the city. World save migration belongs to M2.8.

## Prototype data

The sample sizes are starting values for playtesting. The city is 64 × 64 units and the wilderness 160 × 120 units. The wilderness trail leads from the southern entrance toward a standing stone and a lookout, with an old tree on a side path. Move the existing north-door object to the listed position and add the wilderness south-door object at its listed position. Use a discovery radius of five world units for this prototype.

```json
{
  "schemaVersion": 1,
  "start": {"mapId": "city_main", "spawnId": "plaza"},
  "maps": [
    {
      "id": "city_main",
      "nameKey": "region_city_main",
      "bounds": [-32, -32, 32, 32],
      "walkBounds": [-30, -30, 30, 30],
      "spawnPoints": [
        {"id": "plaza", "position": [0, 0]},
        {"id": "north_gate_arrival", "position": [0, -25]}
      ],
      "travelDoors": [
        {
          "id": "north_gate",
          "objectId": "city_main_north_gate",
          "position": [0, -28],
          "radius": 2,
          "target": {"mapId": "wilderness_north", "spawnId": "south_gate_arrival"}
        }
      ],
      "minimap": {
        "landmarks": [
          {"id": "guild_hall", "position": [-6, 2], "labelKey": "map_guild_hall", "reveal": "always"},
          {"id": "dungeon_portal", "position": [0, -3.8], "labelKey": "map_dungeon_portal", "reveal": "always"}
        ]
      },
      "paths": [[[0, -28], [0, -8]]],
      "visuals": {"groundAssetId": "sg:terrain/slate_cobblestone"}
    },
    {
      "id": "wilderness_north",
      "nameKey": "region_wilderness_north",
      "bounds": [-80, -60, 80, 60],
      "walkBounds": [-78, -58, 78, 58],
      "spawnPoints": [
        {"id": "south_gate_arrival", "position": [0, 53]}
      ],
      "travelDoors": [
        {
          "id": "south_gate",
          "objectId": "wilderness_north_south_gate",
          "position": [0, 56],
          "radius": 2,
          "target": {"mapId": "city_main", "spawnId": "north_gate_arrival"}
        }
      ],
      "minimap": {
        "landmarks": [
          {"id": "standing_stone", "position": [5, 15], "labelKey": "map_standing_stone", "reveal": "discovered"},
          {"id": "old_tree", "position": [-22, 9], "labelKey": "map_old_tree", "reveal": "discovered"},
          {"id": "lookout", "position": [12, -40], "labelKey": "map_lookout", "reveal": "discovered"}
        ]
      },
      "paths": [
        [[0, 56], [0, 41], [5, 15], [3, -8], [12, -40]],
        [[5, 15], [-9, 12], [-22, 9]]
      ],
      "visuals": {"groundAssetId": "sg:terrain/moss_ashen_soil"}
    }
  ]
}
```

## Game Builder exchange v5

Build 14 (1.0.13) supports independent travel gates and arrivals on the two original maps and any additional maps. Build 13 supported custom maps with travel between maps only.

1. In **Scene** or **Map rules**, select the destination map. Use **+ Add spawn** for each arrival. Drag each point or edit its X and Y. The Builder assigns a distinct ID.
2. Select the source map and choose **+ Add gate**. Move the gate in Scene. In **Door linker**, choose **This map** or another map and select an **Arrival spawn**. Set the interaction radius if needed. A new manual gate starts unlinked. Each gate has one destination and several gates can share an arrival.
3. Use **Show arrival** to select the destination in Scene. A dashed line connects the selected gate or spawn to its links on this map. Travel requires an explicit action in the game. Add another gate for a return trip. **Unlink** keeps the arch. **Restore route** reverses an override on an original gate. Reassign incoming gates before deleting a spawn.
4. **+ New map** still adds a 96 × 96 map with automatic entrance and return gates. Review links before **Publish map** on the hosted Builder or **Export for Android** locally. Verify the world revision on Android build 14 or later and use the travel button near each gate.

5. **Duplicate map** copies the selected map into a new ID. It keeps dimensions, props, collision, rules and named spawns. Internal portals target the copy, and the Builder adds entrance and return gates between the source and copy. Outbound links to other maps are cleared on the copy. Assign the background for the copy separately in Assets. Check the links with **Test walk**, then export or publish using the existing schema 5 workflow. Undo and redo treat the copy and its new gates as one edit.

Both bundled maps are required. Additional maps are optional. Each custom map has a `start` spawn and explicit styled objects. Each `doors` entry uses its gate object ID as the key and stores `targetMapId`, `targetSpawnId` and an optional `radius` from 0.1 to 64 (default 2). A route on a bundled travel gate replaces the default. Clearing that override restores the default. Custom gates and referenced arrivals must be on clear walkable ground. New maps require a directed path from and back to the city. Graph checks cannot prove that every route is walkable around obstacles. Use Test walk to check the approach.

The existing 64 KiB world limit applies. Worlds with authored routes, extra arrivals or new maps use schema 5. Basic edits retain schemas 2–4. Build 12 rejects schema 5 and falls back to cached or bundled maps. Dev packages with schema 5 require minimum build 14. Reverting to an earlier world requires a higher revision. If the active map disappears, the hunter returns to the city. [Shared fixture](../test/fixtures/engine/three_maps.json)

### Custom map returns

Schema 5 derives minimap rings from active travel doors. The minimap scales both axes by the same factor and centers the territory. Custom maps support player and portal markers. Discoverable landmarks currently come from the bundled map definitions. A decorative arch with no travel link has no ring.

Gate retries and Tower floors restore the original map and departure point on exit. The camera snaps within the map bounds. **Quick menu → Return to city** instead goes to the city plaza. The local runtime preserves discovered landmarks during this shortcut. Replacing the world or resetting progress clears them. [Checks](../audit/BUILDER_PIPELINE_REVIEW.md#custom-map-returns)

### Map display names

In the local Builder, select **Scene → map → Rename map**. Enter both Arabic and English names, then choose **Save draft**. Check the name alongside the ID in the map selector and Door linker. Switch language to preview each label. **Review text** opens the existing translation table. Check all pending translation edits before **Publish strings.json** on GitHub or **Export strings.json** locally. A new layout also needs **Publish map**. The translation draft lives in the current tab.

Android build 15 reads the display names through the existing locale feed. Bundled maps use `region_city_main` and `region_wilderness_north`. Extra maps use their ID as the translation key. The rename dialog protects existing Android translation keys. For example, a custom map with ID `shop` would share the shop button's translation. Choose a distinct ID when creating a map. Duplication assigns a fresh ID and uses its own translation.

**Use default → Save draft** clears the override. Publish the translation document at a higher revision to restore the bundled name or custom map ID on subsequent refreshes. The ID still binds the original routes, spawns and background. Verify the region label, enlarged minimap and travel prompt after an offline restart.

## Game Builder exchange v4

The [current reader](../lib/core/models/world_map_patch.dart) accepts schemas 1–4. The editor chooses schema 4 for extended zone metadata or geometry such as an ellipse, hollow shape or exterior boundary. The [reviewed delivery snapshot](https://github.com/Taedj/Shadow-Gates/blob/804988a3e575c2a05406f7161feb6524789d619d/content/maps/world.json) contains schema 4, revision 13. Both existing maps still share a 64 KiB UTF-8 limit. Build 5 supports up to schema 3.

Use **Collision → Circle / Box / Chain Line / Pen** and **Attach to** for fixed or object-local bodies. For circles and ellipses, use **Radius X** and **Radius Y**. Editing Y converts a circle into an ellipse. **Wall width** applies to walls and hollow polygons. The runtime transforms points by anchor position and scale. Only `solid` and `boundary` block movement. The editor stores `no_combat`, `trigger` and `spawn_zone` as metadata pending gameplay handlers. [SolidZone](../lib/core/models/solid_zone.dart) · [Engine plan](GAME_ENGINE_MASTER_PLAN.md#current-controls-and-limits)

### Scene and Assets

The local asset library derives one background slot per authored map. **Scene → Map background in Assets → Choose file** selects `world.<mapId>.bg`. For example, `shadow_forest` uses `world.shadow_forest.bg`. Check the framing in Scene. Publish the map and the asset separately. Build 14 supports custom maps. Removing the image restores the terrain fallback after a complete asset refresh. Removing a map keeps its artwork in the library for review.

In the local Builder, use **Scene → Objects → select an object → Open object slot in Assets**. Choose an image, set the ground anchor and return to **Scene** to check the displayed slot. Select a spawn from the list first to drag it independently when it shares a position with a gate.

- **Placement** lives in `world.json`. Scene accepts object scale 0.1–8 and height and radius 0.1–64. Each angle accepts −360° to 360°. **X tilt** (`rotationX`) pitches the artwork toward or away from the ground. **Y turn** (`rotationY`) turns the artwork about its upright axis. **Z roll** reuses the existing `rotation` field and rotates in the screen plane. The artwork pivots at the ground anchor. X and Y default to 0° for existing placements. Equal-depth props draw in ascending ID order.
- **Artwork** lives in `manifest.json`. The renderer looks up `prop.<full ID>`, short ID, inherited or selected variant, the fountain alias where applicable, then lowercase type. The portal skin uses `prop.hub_portal` alone. An uploaded image defaults to anchor (0.5, 0.85). The bundled portal uses (0.5, 0.96). Scene labels generated fallback shapes as approximate previews.
- **Calibration** uses the same ground pivot for rotation and image placement. A regular prop has projected height × object scale × 1.1 × image scale, with width from its frame aspect ratio. The portal uses height × 5.8/6 and radius × 5.8/2.5 × image aspect, both multiplied by projection and the two scales. Android checks rotated artwork at the camera edge.
- **Collision** follows the object's position and scale. Image scale, ground anchor and visual rotation affect the picture only. Use **Draw hitbox** to adjust an asymmetric footprint. Removing a placement removes its attached bodies and keeps its asset. Newly added props skip IDs with existing or staged artwork.

These controls reuse existing world schemas and manifest schema 1. X and Y orientation target Android `1.0.11+12`. Build 11 renders the legacy Z roll. Keep X/Y orientation drafts local until the compatible APK is available. Map and asset updates have separate revisions. [Local verification](../audit/BUILDER_ASSET_REVIEW.md#scene-review)

### Actor facing

Use **Assets → select a hunter, monster or shadow → Map Master Sheet Cells → Facing view**. Choose the action and facing, select the cells in playback order, check the animated preview and click **Apply Mapping**. For example, a four-cell sheet with back, front, left and right walk frames in that order uses `walk_up: [0]`, `walk_down: [1]`, `walk_left: [2]` and `walk_right: [3]`. Map `idle`, attack and other supported actions the same way where artwork exists.

The master sheet stores direction in its existing `stateFrames` and `stateConfig` keys. A matching view wins for that action. A single side profile can be mirrored for the other side. General action artwork remains available for missing views. Upload distinct front and back frames for a visible turn. Directional playback targets Android `1.0.11+12`. [Asset review](../audit/BUILDER_ASSET_REVIEW.md)

## Game Builder exchange v3

Android debug build 5 reads schemas 1, 2 and 3. The [Game Builder](https://taedj.github.io/Shadow-Gates/) publishes schema 3 if a map includes `solids`, `rules` or a styled object with `skin`. Ordinary placements retain schema 2. Both maps together share the 64 KiB UTF-8 budget. The player save format is independent.

- **Scene** · Add a circular body matching the prop footprint or draw a custom hitbox. Select a pine, stone fountain or dungeon portal appearance on the matching object type. A visual portal has no travel link of its own.
- **Collision** · Use Circle, Box, Line or Pen. A filled pen stroke closes into a polygon. An open stroke becomes a wall. Select to drag the shape or its handles. Change attachment and size, disable a body, delete it, undo or redo. The wheel zooms and right-drag pans.
- **Gameplay** · Set `rules.speed` (0.1–5, default 1), `combat` (boolean), `doorRadius` (0.1–64, default 2), `discoveryRadius` (0–512, default 5) `terrain` (city, stone or grass), `weather` (preset ID) and `weatherDensity` (0–1). Defaults use the original scene behavior. Movement speed affects overworld walking and dashes.
- **Legacy maps** · Use **Scene → Spawn points → Remove spawn** or **Map rules → Door linker → Remove old link** to repair unsupported legacy two-map drafts. For new routes use [schema 5](#game-builder-exchange-v5).
- **Map recovery** · The local Builder saves valid edits and the original loaded base in local storage per tab. Open a clean tab at the same location, choose **Map drafts from other tabs → Restore copy**, review any conflicts and publish manually. The original draft remains available until deleted. If storage is unavailable, use **Export for Android**. Recovery covers map JSON only.
- **Test walk** · Drag or use arrows to check clearance. The preview samples small steps. Android sweeps a 0.36-unit player radius along each movement and slides along edges. **Show Hitboxes** reveals the active shapes. A blocked arrival searches nearby walkable space. If the search finds no free point, movement stays blocked until the map is corrected or restored.

Each map can have a `solids` array. Circles use one center point, walls use at least two vertices and a half-width radius, and polygons use at least three points and zero radius. The builder stores boxes as polygons. The following two entries illustrate a fixed wall and an object-local circle.

```json
[
  {"type":"wall","points":[[-5,2],[5,2]],"radius":0.3},
  {"type":"circle","objectId":"city_main_plaza_fountain","points":[[0,0]],"radius":2}
]
```

An attached zone follows its object's position and scale. Off-map objects disable their bodies. Deleting an object in the builder removes linked zones. Setting `enabled` to false keeps a drawing inactive. The backdrop follows the same 2.5D projection as Android. Trace the ground footprint of scenery painted into the backdrop using a map zone.

## Editor exchange v2

The [hosted Game Builder](https://taedj.github.io/Shadow-Gates/) loads the published maps. Drag an object or spawn, edit coordinates or resize the map. **Publish to GitHub** commits changes directly. **Auto-publish** commits after valid edits settle. The [local editor](../tool/world_editor/index.html) offers offline editing with **Open JSON** and **Export for Android**.

Android debug build 4 reads schema versions 1 and 2. The builder uses version 2 for basic edits. The UTF-8 JSON package is capped at 64 KiB. It contains `schemaVersion`, a positive integer `revision` up to 2147483647, and `maps` keyed by existing map ID. Each map has `size` as integer width and height from 64 to 512, `spawns` with all original spawn IDs, and an `objects` table. The original version 1 format requires all original props and applies its legacy placement checks.

Version 2 accepts any finite local `[x,y]` placement, including overlaps. Moving an object outside the map oval hides it and its linked marker, travel trigger and dependent paths. The coordinates stay editable. Removing an entry deletes that prop. Spawns can also sit outside the map. The hunter arrives inside the walkable oval with its two-unit inset.

Built-in props can use a coordinate pair. New or customized props use a record such as `{"position":[4,4],"kind":"tree","radius":2,"height":8,"scale":1.2}`. The editor supports trees, rocks, buildings, gate arches and banners. Android limits radius and height to 0.1–64 and scale to 0.1–8. Travel links follow the original door IDs. Main City draws edited props over a fixed painted background. See the [exchange tests](../test/world_editor_test.dart).

In Android debug Settings on either overworld map, select **Import world for this session** and choose the JSON file. Applying a revision or using the restore icon clears discoveries, resets motion, and places the hunter at the current map's starting point. Canceling or rejecting a file retains the last valid preview. The restore icon ends the preview and returns to the session's original maps.

## Published maps

Builds 3 and later read the [public world](https://raw.githubusercontent.com/Taedj/Shadow-Gates/main/content/maps/world.json) on startup. Build 3 supports schema 1 only. A published file must include both maps. The session starts with the newest validated revision available at entry, falling back to bundled maps. The Settings refresh icon checks for a higher revision for the next launch. To roll back, publish a known good file with a higher revision. See the [publication steps](GITHUB_CONTENT_DELIVERY_PLAN.md#github-publishing-workflow).

## Prototype acceptance

- From the city, the camera renders no wilderness ground or props. From the wilderness, it renders no city ground or props.
- Walking all edges, including near the north door, cannot change maps. A valid interaction transfers in both directions to the named spawn point, clears movement and updates the minimap. Out-of-range interaction and invalid targets leave state unchanged.
- An instance entered from either map returns to the original overworld position. Legacy v1 saves still load and start in the city.
- The minimap uses only the active map, shows the player and exits, and reveals wilderness landmarks as discovered. Icon-only controls keep accessible AR/EN labels and fit landscape phone and tablet safe areas at `844×390` and `1280×720`.
- Verify movement, map readability and walking distances on Android when the playable prototype is ready. Record dimensions as tuning values until then.
