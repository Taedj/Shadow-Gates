import 'dart:convert';

import 'world.dart';
import 'world_content.dart';
import 'world_map.dart';
import 'world_object.dart';

class WorldMapPatch {
  const WorldMapPatch._(this.revision, this.maps, this.objects);

  static const maxBytes = 65536;
  final int revision;
  final Map<String, WorldMap> maps;
  final Map<String, List<WorldObject>> objects;

  factory WorldMapPatch.parse(String source) {
    if (source.length > maxBytes || utf8.encode(source).length > maxBytes) {
      throw const FormatException('Package too large.');
    }
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic> ||
        json.length != 3 ||
        json['schemaVersion'] != 1 ||
        json['revision'] is! int ||
        (json['revision'] as int) < 1 ||
        (json['revision'] as int) > 2147483647 ||
        json['maps'] is! Map<String, dynamic> ||
        (json['maps'] as Map).isEmpty) {
      throw const FormatException('Invalid package header.');
    }
    final maps = <String, WorldMap>{};
    final objects = <String, List<WorldObject>>{};
    for (final entry in (json['maps'] as Map<String, dynamic>).entries) {
      final base = worldMaps[entry.key];
      final content = WorldCatalog.kInitialWorldContent[entry.key];
      final edits = entry.value;
      if (base == null ||
          content == null ||
          edits is! Map<String, dynamic> ||
          edits.length != 3) {
        throw const FormatException('Invalid map ID or edits.');
      }
      final size = edits['size'];
      if (size is! List ||
          size.length != 2 ||
          !size.every((n) => n is int && n >= 64 && n <= 512)) {
        throw const FormatException('Invalid dimensions.');
      }
      final halfWidth = (size[0] as int) / 2;
      final halfHeight = (size[1] as int) / 2;
      final bounds = RegionBounds(
        minX: -halfWidth,
        minY: -halfHeight,
        maxX: halfWidth,
        maxY: halfHeight,
      );
      final walk = RegionBounds(
        minX: 2 - halfWidth,
        minY: 2 - halfHeight,
        maxX: halfWidth - 2,
        maxY: halfHeight - 2,
      );
      final positions = _positions(edits['objects'], {
        for (final object in content.objects)
          if (object.kind != WorldObjectKind.road) object.id,
      }, walk);
      final spawns = _positions(
        edits['spawns'],
        base.spawnPoints.keys.toSet(),
        walk,
      );
      final doors = [
        for (final door in base.travelDoors)
          TravelDoor(
            door.id,
            door.objectId,
            positions[door.objectId] ?? door.position,
            door.targetMapId,
            door.targetSpawnId,
            radius: door.radius,
          ),
      ];
      for (final door in doors) {
        final p = door.position;
        final r = door.radius;
        if (!walk.contains(WorldPosition(p.x - r, p.y - r)) ||
            !walk.contains(WorldPosition(p.x + r, p.y + r))) {
          throw const FormatException('Door extends outside walk bounds.');
        }
        for (final spawn in spawns.values) {
          final dx = spawn.x - p.x;
          final dy = spawn.y - p.y;
          if (dx * dx + dy * dy <= r * r) {
            throw const FormatException('Spawn overlaps a travel door.');
          }
        }
      }
      // Resolve against the original placement so moving a marker twice
      // cannot also move an unrelated object at its previous destination.
      WorldPosition moveAnchor(WorldPosition point) {
        for (final object in content.objects) {
          if (object.x == point.x &&
              object.y == point.y &&
              positions.containsKey(object.id)) {
            return positions[object.id]!;
          }
        }
        return point;
      }

      maps[entry.key] = WorldMap(
        id: base.id,
        nameKey: base.nameKey,
        bounds: bounds,
        walkBounds: walk,
        spawnPoints: Map.unmodifiable(spawns),
        travelDoors: List.unmodifiable(doors),
        landmarks: List.unmodifiable([
          for (final marker in base.landmarks)
            MapLandmark(
              marker.id,
              moveAnchor(marker.position),
              marker.labelKey,
              always: marker.always,
            ),
        ]),
        groundAssetId: base.groundAssetId,
        paths: List.unmodifiable([
          for (final path in base.paths)
            List<WorldPosition>.unmodifiable(path.map(moveAnchor)),
        ]),
      );
      if (maps[entry.key]!.paths
          .expand((path) => path)
          .any((point) => !walk.contains(point))) {
        throw const FormatException('Trail outside walk bounds.');
      }
      objects[entry.key] = List.unmodifiable([
        for (final object in content.objects) object.at(positions[object.id]),
      ]);
    }
    return WorldMapPatch._(
      json['revision'] as int,
      Map.unmodifiable(maps),
      Map.unmodifiable(objects),
    );
  }

  static Map<String, WorldPosition> _positions(
    Object? raw,
    Set<String> knownIds,
    RegionBounds bounds,
  ) {
    if (raw is! Map<String, dynamic> || raw.length != knownIds.length) {
      throw const FormatException('Invalid position table.');
    }
    return raw.map((id, value) {
      if (!knownIds.contains(id) ||
          value is! List ||
          value.length != 2 ||
          value[0] is! num ||
          value[1] is! num) {
        throw const FormatException('Invalid position or object ID.');
      }
      final point = WorldPosition(
        (value[0] as num).toDouble(),
        (value[1] as num).toDouble(),
      );
      if (!bounds.contains(point)) {
        throw const FormatException('Position outside walk bounds.');
      }
      return MapEntry(id, point);
    });
  }
}
