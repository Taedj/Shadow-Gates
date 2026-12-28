import 'world_map.dart';

/// Pure-Dart validation contract for multi-map travel doors and safe arrival
/// points (`M4.1`). Ensures no door targets a missing map/spawn or drops the
/// player inside a blocking solid zone.
class MapLinkIssue {
  const MapLinkIssue(this.mapId, this.doorId, this.message);

  final String mapId;
  final String doorId;
  final String message;

  @override
  String toString() => '$mapId/$doorId: $message';
}

class MapLinkContract {
  static List<MapLinkIssue> validate(Map<String, WorldMap> maps) {
    final issues = <MapLinkIssue>[];
    for (final map in maps.values) {
      for (final door in map.travelDoors) {
        final target = maps[door.targetMapId];
        if (target == null) {
          issues.add(MapLinkIssue(
            map.id,
            door.id,
            'Target map "${door.targetMapId}" does not exist.',
          ));
          continue;
        }
        final spawn = target.spawnPoints[door.targetSpawnId];
        if (spawn == null) {
          issues.add(MapLinkIssue(
            map.id,
            door.id,
            'Target spawn "${door.targetSpawnId}" missing in "${target.id}".',
          ));
          continue;
        }
        final clamped = target.clampWalkable(spawn.x, spawn.y);
        final dx = clamped.x - spawn.x;
        final dy = clamped.y - spawn.y;
        if (dx * dx + dy * dy > 1e-6) {
          issues.add(MapLinkIssue(
            map.id,
            door.id,
            'Arrival "${door.targetSpawnId}" in "${target.id}" is outside walkable bounds.',
          ));
        }
      }
    }
    return List.unmodifiable(issues);
  }
}
