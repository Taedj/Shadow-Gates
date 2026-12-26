/// Pure-Dart region management for the overworld.
///
/// Responsible for:
///   - Deterministic region lookup via `WorldDefinition.regionForPosition`
///   - Active-region and neighbor-region tracking (residency set)
///   - Walkable union containment for connected regions (handles the
///     inverted-T geometry of `kInitialWorld`)
///   - Lightweight region-transition callbacks
///
/// Zero Flutter imports. No rendering, simulation, or camera dependencies.
library;

import 'package:shadow_gates/core/models/world.dart';

/// Signature for region transition notifications: `(fromId, toId)`.
/// `fromId` is `null` for the initial activation.
typedef RegionChangedCallback = void Function(String? fromId, String toId);

/// Tracks which region the player is currently in and which regions are
/// resident (active + neighbors). Does not own movement or collision logic.
class RegionManager {
  RegionManager(this.world);

  /// The world definition this manager resolves regions against.
  final WorldDefinition world;

  String? _activeRegionId;
  (String? fromId, String toId)? _lastTransition;

  /// Callback fired when `activeRegionId` changes.
  RegionChangedCallback? onRegionChanged;

  /// Currently active region ID, or `null` if not yet activated.
  String? get activeRegionId => _activeRegionId;

  /// Currently active `Region`, or `null` if not yet activated.
  Region? get activeRegion =>
      _activeRegionId == null ? null : world.regionById(_activeRegionId!);

  /// Last region transition, if any: `(fromId, toId)`.
  (String? fromId, String toId)? get lastTransition => _lastTransition;

  /// Read-only resident IDs, active first and then neighbors in world order.
  /// Empty when no region is active.
  Set<String> get loadedRegionIds {
    final region = activeRegion;
    if (region == null) return const {};
    return Set.unmodifiable([region.id, ...region.neighborIds]);
  }

  /// Whether [id] references a known region.
  bool hasRegion(String id) => world.hasRegion(id);

  /// Region by ID, or `null` if unknown.
  Region? regionById(String id) => world.regionById(id);

  /// Neighbor IDs of [regionId], or an empty list if unknown.
  List<String> neighborIds(String regionId) {
    final r = world.regionById(regionId);
    return r == null ? const [] : List.unmodifiable(r.neighborIds);
  }

  /// Whether [x, y] lies inside [regionId]'s bounds.
  bool isInRegion(String regionId, double x, double y) {
    final r = world.regionById(regionId);
    return r != null && r.bounds.contains(WorldPosition(x, y));
  }

  /// Whether [x, y] lies inside any resident (loaded) region's bounds.
  /// Used for walkable union containment (inverted-T geometry aware).
  bool isWalkable(double x, double y) {
    final position = WorldPosition(x, y);
    for (final id in loadedRegionIds) {
      final r = world.regionById(id);
      if (r != null && r.bounds.contains(position)) return true;
    }
    return false;
  }

  /// Resolves the region containing [x, y] and updates the active region if
  /// it changed.
  ///
  /// If the position is outside all regions, retains the last valid
  /// `activeRegionId` and returns it unchanged.
  ///
  /// Returns the active region ID after resolution.
  String? updatePlayerPosition(double x, double y) {
    final region = world.regionForPosition(WorldPosition(x, y));
    return region == null ? _activeRegionId : setActiveRegion(region.id);
  }

  /// Explicitly activates [regionId] (e.g. at game start or region switch).
  ///
  /// Returns the active region ID, or the current one if [regionId] is
  /// unknown or unchanged.
  String? setActiveRegion(String regionId) {
    if (_activeRegionId == regionId || !world.hasRegion(regionId)) {
      return _activeRegionId;
    }

    final previousRegionId = _activeRegionId;
    _activeRegionId = regionId;
    _lastTransition = (previousRegionId, regionId);
    onRegionChanged?.call(previousRegionId, regionId);
    return _activeRegionId;
  }

  /// Clears the active region.
  void clear() {
    _activeRegionId = null;
    _lastTransition = null;
  }
}
