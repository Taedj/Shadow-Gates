class WorldPosition {
  const WorldPosition(this.x, this.y);
  final double x;
  final double y;
}

enum RegionType { city, wilderness, dungeon, tower }

class RegionBounds {
  const RegionBounds({required this.minX, required this.minY, required this.maxX, required this.maxY})
      : assert(minX <= maxX, 'minX must be <= maxX'),
        assert(minY <= maxY, 'minY must be <= maxY');

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  bool contains(WorldPosition p) =>
      p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY;
}

class Region {
  const Region({
    required this.id,
    required this.nameKey,
    required this.type,
    required this.bounds,
    this.neighborIds = const [],
  });

  final String id;
  final String nameKey;
  final RegionType type;
  final RegionBounds bounds;
  final List<String> neighborIds;
}

class WorldDefinition {
  WorldDefinition({required this.id, required this.regions, required this.startRegionId})
      : assert(_uniqueIds(regions), 'Region IDs must be unique'),
        assert(_validStart(startRegionId, regions), 'startRegionId must reference an existing region'),
        assert(_validNeighbors(regions), 'All neighbor IDs must reference existing regions');

  final String id;
  final List<Region> regions;
  final String startRegionId;

  static bool _uniqueIds(List<Region> regions) {
    final seen = <String>{};
    for (final r in regions) {
      if (!seen.add(r.id)) return false;
    }
    return true;
  }

  static bool _validStart(String startId, List<Region> regions) {
    return regions.any((r) => r.id == startId);
  }

  static bool _validNeighbors(List<Region> regions) {
    final ids = regions.map((r) => r.id).toSet();
    for (final r in regions) {
      for (final n in r.neighborIds) {
        if (!ids.contains(n)) return false;
      }
    }
    return true;
  }

  Region? regionById(String id) {
    for (final r in regions) {
      if (r.id == id) return r;
    }
    return null;
  }

  bool hasRegion(String id) => regionById(id) != null;

  /// Returns the first registered region whose bounds contain [position].
  /// Boundary ownership policy: regions are evaluated in registration order;
  /// the first containing region wins, so shared boundary lines are owned by
  /// the earlier-registered region (no gaps, no ambiguous dual ownership).
  Region? regionForPosition(WorldPosition position) {
    for (final r in regions) {
      if (r.bounds.contains(position)) return r;
    }
    return null;
  }
}

final WorldDefinition kInitialWorld = WorldDefinition(
  id: 'shadow_gates_world_v1',
  startRegionId: 'city_main',
  regions: [
    Region(
      id: 'city_main',
      nameKey: 'region_city_main',
      type: RegionType.city,
      bounds: RegionBounds(minX: -20, minY: -20, maxX: 20, maxY: 20),
      neighborIds: ['wilderness_north'],
    ),
    Region(
      id: 'wilderness_north',
      nameKey: 'region_wilderness_north',
      type: RegionType.wilderness,
      bounds: RegionBounds(minX: -40, minY: -60, maxX: 40, maxY: -20),
      neighborIds: ['city_main'],
    ),
  ],
);
