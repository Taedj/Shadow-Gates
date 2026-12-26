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
  });

  final String id;
  final WorldPosition position;
  final String labelKey;
  final bool always;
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
