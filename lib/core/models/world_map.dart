import 'dart:math' as math;

import 'solid_zone.dart';
import 'world.dart';

class TravelDoor {
  const TravelDoor(
    this.id,
    this.objectId,
    this.position,
    this.targetMapId,
    this.targetSpawnId, {
    this.radius = 2,
  });

  final String id;
  final String objectId;
  final WorldPosition position;
  final String targetMapId;
  final String targetSpawnId;
  final double radius;
}

class MapLandmark {
  const MapLandmark(
    this.id,
    this.position,
    this.labelKey, {
    this.always = false,
    this.nameEn,
    this.nameAr,
  });

  final String id;
  final WorldPosition position;
  final String labelKey;
  final bool always;
  final String? nameEn;
  final String? nameAr;
}

class WorldMap {
  const WorldMap({
    required this.id,
    required this.nameKey,
    required this.bounds,
    required this.walkBounds,
    required this.spawnPoints,
    required this.travelDoors,
    required this.landmarks,
    required this.groundAssetId,
    required this.paths,
    this.solids = const [],
    this.speed = 1,
    this.discoveryRadius = landmarkDiscoveryRadius,
    this.combat = false,
    this.isDungeon = false,
    this.terrain = 'city',
    this.weather = 'mana_motes',
    this.weatherDensity = 0.6,
  });

  final String id;
  final String nameKey;
  final RegionBounds bounds;
  final RegionBounds walkBounds;
  final Map<String, WorldPosition> spawnPoints;
  final List<TravelDoor> travelDoors;
  final List<MapLandmark> landmarks;
  final String groundAssetId;
  final List<List<WorldPosition>> paths;
  final List<SolidZone> solids;
  final double speed;
  final double discoveryRadius;
  final bool combat;
  final bool isDungeon;
  final String terrain;
  final String weather;
  final double weatherDensity;

  double get centerX => (bounds.minX + bounds.maxX) / 2;
  double get centerY => (bounds.minY + bounds.maxY) / 2;
  double get radiusX => (bounds.maxX - bounds.minX) / 2;
  double get radiusY => (bounds.maxY - bounds.minY) / 2;
  double get walkRadiusX => (walkBounds.maxX - walkBounds.minX) / 2;
  double get walkRadiusY => (walkBounds.maxY - walkBounds.minY) / 2;

  bool containsTerritory(double x, double y) {
    final nx = (x - centerX) / radiusX;
    final ny = (y - centerY) / radiusY;
    return nx * nx + ny * ny <= 1;
  }

  List<SolidZone> zonesIn(double left, double top, double right, double bottom,
      {bool terrainOnly = false}) {
    final layer = solids;
    return layer is ZoneChunks
        ? layer.query(left, top, right, bottom, terrainOnly: terrainOnly) : layer;
  }

  List<SolidZone> zonesAt(double x, double y) => zonesIn(x, y, x, y);

  bool blockedAt(double x, double y) => zonesAt(x, y).any((zone) => zone.covers(x, y));

  bool allowsCombat(double x, double y) => combat && !zonesAt(x, y).any(
    (zone) => zone.gameplay && zone.role == ZoneRole.noCombat && zone.overlapsHunter(x, y),
  );

  bool isOccludedAt(double x, double y) => zonesAt(x, y).any(
    (zone) => zone.role == ZoneRole.occlusion && zone.overlapsHunter(x, y),
  );

  bool clearCombatPath(double x, double y, double toX, double toY) {
    if (solids.isEmpty) return combat;
    final zones = zonesIn(math.min(x, toX), math.min(y, toY), math.max(x, toX), math.max(y, toY));
    return combat && hasCombatPath(zones, x, y, toX, toY);
  }

  bool canPlaceEntrance(WorldPosition point) {
    final clamped = clampWalkable(point.x, point.y);
    if (clamped.x != point.x || clamped.y != point.y || blockedAt(point.x, point.y)) return false;
    for (final door in travelDoors) {
      final dx = point.x - door.position.x;
      final dy = point.y - door.position.y;
      if (dx * dx + dy * dy <= door.radius * door.radius) return false;
    }
    return true;
  }

  double speedAt(double x, double y) {
    for (final zone in zonesIn(x, y, x, y, terrainOnly: true).reversed) {
      if (zone.surface != null && zone.containsGroundPoint(x, y)) {
        return (speed * zone.surface!.speed).clamp(0.1, 5.0);
      }
    }
    return speed;
  }

  WorldPosition move(double x, double y, double nextX, double nextY) {
    final target = clampWalkable(nextX, nextY);
    if (solids.isEmpty) return target;
    // An entirely blocked map has no valid arrival. Keep the hunter stationary.
    // Sliding can change direction, but cannot extend the requested travel.
    final dx = target.x - x, dy = target.y - y;
    final reach = math.sqrt(dx * dx + dy * dy);
    final nearby = zonesIn(x - reach, y - reach, x + reach, y + reach);
    if (nearby.any((zone) => zone.covers(x, y))) return WorldPosition(x, y);
    return moveAroundSolids(nearby, x, y, target, clampWalkable);
  }

  // Authored arrivals may overlap solid art. Search outwards only on entry.
  WorldPosition arrival(WorldPosition spawn) {
    final start = clampWalkable(spawn.x, spawn.y);
    bool clear(WorldPosition p) => !blockedAt(p.x, p.y);
    if (clear(start)) return start;
    final limit = math.max(radiusX, radiusY) * 2;
    for (
      var distance = 0.5;
      distance <= limit;
      distance += math.max(0.5, distance / 16)
    ) {
      for (var i = 0; i < 48; i++) {
        final angle = i * math.pi / 24;
        final candidate = clampWalkable(
          start.x + math.cos(angle) * distance,
          start.y + math.sin(angle) * distance,
        );
        if (clear(candidate)) return candidate;
      }
    }
    return start;
  }

  /// Clamps a world coordinate inside the territory's circular/elliptical
  /// walkable boundary so gameplay matches the rendered & minimap shape.
  WorldPosition clampWalkable(double x, double y) {
    final cx = (walkBounds.minX + walkBounds.maxX) / 2;
    final cy = (walkBounds.minY + walkBounds.maxY) / 2;
    final rx = math.max(1e-3, walkRadiusX);
    final ry = math.max(1e-3, walkRadiusY);
    final nx = (x - cx) / rx;
    final ny = (y - cy) / ry;
    final distSq = nx * nx + ny * ny;
    if (distSq <= 1.0) {
      return WorldPosition(x, y);
    }
    final dist = math.sqrt(distSq);
    return WorldPosition(cx + (nx / dist) * rx, cy + (ny / dist) * ry);
  }
}

const cityMapId = 'city_main';
const wildernessMapId = 'wilderness_north';
const startingSpawnId = 'plaza';
const landmarkDiscoveryRadius = 5.0;

const worldMaps = {
  cityMapId: WorldMap(
    id: cityMapId,
    nameKey: 'region_city_main',
    bounds: RegionBounds(minX: -32, minY: -32, maxX: 32, maxY: 32),
    walkBounds: RegionBounds(minX: -30, minY: -30, maxX: 30, maxY: 30),
    spawnPoints: {
      startingSpawnId: WorldPosition(0, 0),
      'north_gate_arrival': WorldPosition(0, -25),
    },
    travelDoors: [
      TravelDoor(
        'north_gate',
        'city_main_north_gate',
        WorldPosition(0, -28),
        wildernessMapId,
        'south_gate_arrival',
      ),
    ],
    landmarks: [
      MapLandmark(
        'guild_hall',
        WorldPosition(-6, 2),
        'map_guild_hall',
        always: true,
      ),
      MapLandmark(
        'dungeon_portal',
        WorldPosition(0, -3.8),
        'map_dungeon_portal',
        always: true,
      ),
    ],
    groundAssetId: 'sg:terrain/slate_cobblestone',
    paths: [
      [WorldPosition(0, -28), WorldPosition(0, -8)],
    ],
  ),
  wildernessMapId: WorldMap(
    id: wildernessMapId,
    combat: true,
    terrain: 'grass',
    nameKey: 'region_wilderness_north',
    bounds: RegionBounds(minX: -80, minY: -60, maxX: 80, maxY: 60),
    walkBounds: RegionBounds(minX: -78, minY: -58, maxX: 78, maxY: 58),
    spawnPoints: {'south_gate_arrival': WorldPosition(0, 53)},
    travelDoors: [
      TravelDoor(
        'south_gate',
        'wilderness_north_south_gate',
        WorldPosition(0, 56),
        cityMapId,
        'north_gate_arrival',
      ),
    ],
    landmarks: [
      MapLandmark('standing_stone', WorldPosition(5, 15), 'map_standing_stone'),
      MapLandmark('old_tree', WorldPosition(-22, 9), 'map_old_tree'),
      MapLandmark('lookout', WorldPosition(12, -40), 'map_lookout'),
    ],
    groundAssetId: 'sg:terrain/moss_ashen_soil',
    paths: [
      [
        WorldPosition(0, 56),
        WorldPosition(0, 41),
        WorldPosition(5, 15),
        WorldPosition(3, -8),
        WorldPosition(12, -40),
      ],
      [WorldPosition(5, 15), WorldPosition(-9, 12), WorldPosition(-22, 9)],
    ],
  ),
};
