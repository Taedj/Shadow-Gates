# World map and travel contract v1

The first M2.6 prototype uses compiled Dart definitions in [world_map.dart](../lib/core/models/world_map.dart). The JSON example documents the underlying world. The [editor exchange](#editor-exchange-v1) supplies placement overrides for the debug game.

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

## Editor exchange v1

Open [World Editor](../tool/world_editor/index.html) locally. Drag an object or spawn, edit coordinates, resize the map, and select **Export for Android**. Use **Open JSON** to resume a saved revision. The editor keeps edits in memory until export.

The UTF-8 JSON package is capped at 64 KiB. It contains `schemaVersion` 1, a positive integer `revision`, and `maps` keyed by existing map ID. Each included map has `size` as integer width and height from 64 to 512, plus `objects` and `spawns` keyed by their existing IDs with finite local `[x,y]` coordinates. Every editable object and spawn on that map is required. The editor exports both maps. Roads follow their existing paths and linked endpoints. The [browser export fixture](../test/world_editor_test.dart) shows the complete exchange format.

Bounds are centered at the origin with a two-unit walk inset. Spawn points must lie outside the two-unit door radius. Door circles and paths must fit inside walkable space. The game stages the whole revision before replacing the active preview. Travel targets, interaction radii, localization keys and object types come from bundled definitions.

In Android debug Settings on either overworld map, select **Import world for this session** and choose the JSON file. Applying a revision or using the restore icon clears discoveries, resets motion, and places the hunter at the current map's starting point. Canceling or rejecting a file retains the last valid preview. Restarting the game restores bundled maps.

## Prototype acceptance

- From the city, the camera renders no wilderness ground or props. From the wilderness, it renders no city ground or props.
- Walking all edges, including near the north door, cannot change maps. A valid interaction transfers in both directions to the named spawn point, clears movement and updates the minimap. Out-of-range interaction and invalid targets leave state unchanged.
- An instance entered from either map returns to the original overworld position. Legacy v1 saves still load and start in the city.
- The minimap uses only the active map, shows the player and exits, and reveals wilderness landmarks as discovered. Icon-only controls keep accessible AR/EN labels and fit landscape phone and tablet safe areas at `844×390` and `1280×720`.
- Verify movement, map readability and walking distances on Android when the playable prototype is ready. Record dimensions as tuning values until then.
