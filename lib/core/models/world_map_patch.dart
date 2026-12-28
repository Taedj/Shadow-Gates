import 'dart:convert';

import 'capability_registry.dart';
import 'solid_zone.dart';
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

  // A published revision must stand alone. Editor previews can be partial.
  factory WorldMapPatch.parsePublished(String source) {
    final patch = WorldMapPatch.parse(source);
    if (patch.maps.length != worldMaps.length) {
      throw const FormatException('Incomplete published world.');
    }
    return patch;
  }

  factory WorldMapPatch.parse(String source) {
    if (source.length > maxBytes || utf8.encode(source).length > maxBytes) {
      throw const FormatException('Package too large.');
    }
    final json = jsonDecode(source);
    if (json is! Map<String, dynamic> ||
        json.length != 3 ||
        json['schemaVersion'] is! int ||
        !const [1, 2, 3, 4].contains(json['schemaVersion']) ||
        json['revision'] is! int ||
        (json['revision'] as int) < 1 ||
        (json['revision'] as int) > 2147483647 ||
        json['maps'] is! Map<String, dynamic> ||
        (json['maps'] as Map).isEmpty) {
      throw const FormatException('Invalid package header.');
    }
    final maps = <String, WorldMap>{};
    final objects = <String, List<WorldObject>>{};
    final custom = json['schemaVersion'] != 1;
    final builder = (json['schemaVersion'] as int) >= 3;
    for (final entry in (json['maps'] as Map<String, dynamic>).entries) {
      final base = worldMaps[entry.key];
      final content = WorldCatalog.kInitialWorldContent[entry.key];
      final edits = entry.value;
      if (base == null ||
          content == null ||
          edits is! Map<String, dynamic> ||
          edits.keys.any(
            (key) =>
                !const {'size', 'objects', 'spawns'}.contains(key) &&
                !(builder && (key == 'solids' || key == 'rules' || key == 'doors')),
          )) {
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
      final original = {
        for (final object in content.objects)
          if (object.kind != WorldObjectKind.road) object.id: object,
      };
      final authored = custom
          ? _objects(edits['objects'], original, base.id, builder)
          : null;
      final positions = authored == null
          ? _positions(edits['objects'], original.keys.toSet(), walk)
          : {
              for (final object in authored)
                object.id: WorldPosition(object.x, object.y),
            };
      final spawns = _positions(
        edits['spawns'],
        base.spawnPoints.keys.toSet(),
        custom ? null : walk,
      );
      bool insideTerritory(WorldPosition point) {
        final x = point.x / halfWidth;
        final y = point.y / halfHeight;
        return x * x + y * y <= 1;
      }

      final rules = edits['rules'] ?? const <String, dynamic>{};
      if (rules is! Map<String, dynamic> ||
          rules.keys.any(
            (key) => !const {
              'combat',
              'speed',
              'doorRadius',
              'discoveryRadius',
              'terrain',
              'weather',
              'weatherDensity',
            }.contains(key),
          ) ||
          (rules['combat'] ?? base.combat) is! bool ||
          !const [
            'grass',
            'city',
            'stone',
          ].contains(rules['terrain'] ?? base.terrain) ||
          !const [
            'none',
            'mana_motes',
            'snow',
            'embers',
            'spores',
            'crimson_ash',
          ].contains(rules['weather'] ?? base.weather)) {
        throw const FormatException('Invalid map rules.');
      }
      double rule(String key, double fallback, double min, double max) {
        final value = rules[key] ?? fallback;
        if (value is! num || !value.isFinite || value < min || value > max) {
          throw const FormatException('Invalid map rule value.');
        }
        return value.toDouble();
      }

      final doors = <TravelDoor>[];
      // Base doors (hardcoded in world_map.dart) — resolved against placed objects
      for (final door in base.travelDoors) {
        if (positions.containsKey(door.objectId)) {
          doors.add(TravelDoor(
            door.id,
            door.objectId,
            positions[door.objectId] ?? door.position,
            door.targetMapId,
            door.targetSpawnId,
            radius: rule('doorRadius', door.radius, 0.1, 64),
          ));
        }
      }
      // Custom doors from the Game Builder — keyed by gate object id
      final customDoors = edits['doors'];
      if (customDoors is Map<String, dynamic>) {
        for (final entry in customDoors.entries) {
          final objectId = entry.key;
          final doorData = entry.value;
          if (doorData is! Map<String, dynamic>) continue;
          if (!positions.containsKey(objectId)) continue;
          final targetMapId = doorData['targetMapId'] as String?;
          final targetSpawnId = doorData['targetSpawnId'] as String?;
          if (targetMapId == null || targetSpawnId == null) continue;
          final radius = (doorData['radius'] as num?)?.toDouble() ?? 2.0;
          doors.add(TravelDoor(
            objectId,
            objectId,
            positions[objectId]!,
            targetMapId,
            targetSpawnId,
            radius: radius.clamp(0.1, 64.0),
          ));
        }
      }
      // Validate base-map doors (custom maps keep prior behavior)
      if (!custom) {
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

      bool keepLandmark(WorldPosition point) {
        for (final object in original.values) {
          if (object.x == point.x && object.y == point.y) {
            final placed = positions[object.id];
            return placed != null && insideTerritory(placed);
          }
        }
        return insideTerritory(point);
      }

      maps[entry.key] = WorldMap(
        id: base.id,
        nameKey: base.nameKey,
        bounds: bounds,
        walkBounds: walk,
        speed: CapabilityRegistry.mapRulesSpeed.validateDouble(rules['speed']),
        discoveryRadius: rule('discoveryRadius', base.discoveryRadius, 0, 512),
        combat: rules['combat'] as bool? ?? base.combat,
        terrain: rules['terrain'] as String? ?? base.terrain,
        weather: rules['weather'] as String? ?? base.weather,
        weatherDensity: rule('weatherDensity', base.weatherDensity, 0, 1),
        solids: _solids(edits['solids'], authored, insideTerritory),
        spawnPoints: Map.unmodifiable(spawns),
        travelDoors: List.unmodifiable(
          doors.where((door) => insideTerritory(door.position)),
        ),
        landmarks: List.unmodifiable([
          for (final marker in base.landmarks)
            if (keepLandmark(marker.position))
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
            if (path.every(keepLandmark))
              List<WorldPosition>.unmodifiable(path.map(moveAnchor)),
        ]),
      );
      if (!custom &&
          maps[entry.key]!.paths
              .expand((path) => path)
              .any((point) => !walk.contains(point))) {
        throw const FormatException('Trail outside walk bounds.');
      }
      objects[entry.key] = List.unmodifiable(
        authored ??
            [
              for (final object in content.objects)
                object.at(positions[object.id]),
            ],
      );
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
    RegionBounds? bounds,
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
      if (!point.x.isFinite ||
          !point.y.isFinite ||
          (bounds != null && !bounds.contains(point))) {
        throw const FormatException('Position outside walk bounds.');
      }
      return MapEntry(id, point);
    });
  }

  static List<SolidZone> _solids(
    Object? raw,
    List<WorldObject>? objects,
    bool Function(WorldPosition point) inside,
  ) {
    if (raw == null) return const [];
    if (raw is! List || objects == null) {
      throw const FormatException('Invalid solid layer.');
    }
    final anchors = {for (final obj in objects) obj.id: obj};
    final result = <SolidZone>[];
    for (final entry in raw) {
      if (entry is! Map<String, dynamic>) {
        throw const FormatException('Invalid solid.');
      }
      final anchor = anchors[entry['objectId']];
      final type = SolidKind.values.asNameMap()[entry['type']];
      final points = entry['points'];
      final radius = entry['radius'];
      if (type == null ||
          points is! List ||
          ((type == SolidKind.circle || type == SolidKind.ellipse) &&
              points.length != 1) ||
          (type == SolidKind.wall && points.length < 2) ||
          (type == SolidKind.polygon && points.length < 3) ||
          radius is! num ||
          !radius.isFinite ||
          radius > 65536 ||
          (type == SolidKind.polygon ? radius < 0 : radius <= 0) ||
          (entry['objectId'] != null && anchor == null) ||
          (entry['enabled'] ?? true) is! bool) {
        throw const FormatException('Invalid solid geometry.');
      }
      final rawRadiusY = entry['radiusY'];
      if (rawRadiusY != null &&
          (rawRadiusY is! num ||
              !rawRadiusY.isFinite ||
              rawRadiusY <= 0 ||
              rawRadiusY > 65536)) {
        throw const FormatException('Invalid solid radiusY.');
      }
      final rawFill = entry['fill'];
      if (rawFill != null && rawFill is! bool) {
        throw const FormatException('Invalid solid fill flag.');
      }
      final side = entry['side'] == 'exterior'
          ? SolidSide.exterior
          : SolidSide.interior;
      final role = switch (entry['role']) {
        'boundary' => ZoneRole.boundary,
        'no_combat' => ZoneRole.noCombat,
        'trigger' => ZoneRole.trigger,
        'spawn_zone' => ZoneRole.spawnZone,
        _ => ZoneRole.solid,
      };
      final scale = anchor?.scale ?? 1.0;
      final transformed = <WorldPosition>[];
      for (final pair in points) {
        if (pair is! List ||
            pair.length != 2 ||
            pair.any((v) => v is! num || !v.isFinite || v.abs() > 65536)) {
          throw const FormatException('Invalid solid point.');
        }
        final x = (anchor?.x ?? 0.0) + (pair[0] as num) * scale;
        final y = (anchor?.y ?? 0.0) + (pair[1] as num) * scale;
        if (!x.isFinite || !y.isFinite) {
          throw const FormatException('Invalid solid position.');
        }
        transformed.add(WorldPosition(x, y));
      }
      if (entry['enabled'] == false ||
          (anchor != null && !inside(WorldPosition(anchor.x, anchor.y)))) {
        continue;
      }
      if (!(radius * scale).isFinite) {
        throw const FormatException('Invalid solid radius.');
      }
      result.add(
        SolidZone(
          type,
          transformed,
          radius.toDouble() * scale,
          radiusY: rawRadiusY != null ? (rawRadiusY as num).toDouble() * scale : null,
          fill: rawFill as bool? ?? true,
          side: side,
          role: role,
          name: entry['name'] is String ? entry['name'] as String : '',
        ),
      );
    }
    return List.unmodifiable(result);
  }

  static List<WorldObject> _objects(
    Object? raw,
    Map<String, WorldObject> original,
    String mapId,
    bool builder,
  ) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Invalid object table.');
    }
    return [
      for (final entry in raw.entries)
        _object(entry.key, entry.value, original[entry.key], mapId, builder),
    ];
  }

  static WorldObject _object(
    String id,
    Object? data,
    WorldObject? original,
    String mapId,
    bool builder,
  ) {
    final settings = data is Map<String, dynamic> ? data : null;
    final coords = _positions(
      {id: settings == null ? data : settings['position']},
      {id},
      null,
    )[id]!;
    if (settings == null &&
        original != null &&
        coords.x == original.x &&
        coords.y == original.y) {
      return original;
    }
    final kind = settings == null
        ? original?.kind
        : WorldObjectKind.values.asNameMap()[settings['kind']];
    if (!RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(id) ||
        kind == null ||
        kind == WorldObjectKind.road) {
      throw const FormatException('Invalid object ID or kind.');
    }
    double metric(String key, double fallback, double max) {
      final value = settings?[key] ?? fallback;
      if (value is! num || !value.isFinite) {
        throw const FormatException('Invalid object dimensions.');
      }
      return value.clamp(0.1, max).toDouble();
    }

    var variant = kind == original?.kind ? original!.variant : '';
    if (builder && settings?['skin'] != null) {
      final skin = settings!['skin'];
      if (skin != '' &&
          !(kind == WorldObjectKind.tree && skin == 'pine') &&
          !(kind == WorldObjectKind.building && skin == 'stone_fountain') &&
          !(kind == WorldObjectKind.gateArch && skin == 'hub_portal')) {
        throw const FormatException('Unknown object artwork.');
      }
      variant = skin as String;
    }
    final rawRotation = settings?['rotation'] ?? original?.rotation ?? 0.0;
    if (rawRotation is! num || !rawRotation.isFinite) {
      throw const FormatException('Invalid object rotation.');
    }
    final rotation = rawRotation.clamp(-360.0, 360.0).toDouble();
    return WorldObject(
      id: id,
      regionId: mapId,
      kind: kind,
      x: coords.x,
      y: coords.y,
      radius: metric('radius', original?.radius ?? 1.5, 64),
      height: metric('height', original?.height ?? 3, 64),
      scale: metric('scale', original?.scale ?? 1, 8),
      variant: variant,
      rotation: rotation,
      rotationX: CapabilityRegistry.propRotationX.validateDouble(
        settings?['rotationX'] ?? original?.rotationX,
      ),
      rotationY: CapabilityRegistry.propRotationY.validateDouble(
        settings?['rotationY'] ?? original?.rotationY,
      ),
      authored: true,
    );
  }
}
