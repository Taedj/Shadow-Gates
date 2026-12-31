part of 'simulation.dart';

/// The primary entrance is the implicit first placement on older saves.
/// Save the actual marker key so reordering the pool cannot move a Gate.
class _GatePlacement {
  _GatePlacement(
    this.marker,
    this.generation,
    this.readyAt, {
    this.discovered = false,
    this.pending = false,
  });

  final String marker;
  final int generation;
  final int readyAt;
  bool discovered;
  final bool pending;

  Map<String, Object> toJson() => {
    'marker': marker,
    'generation': generation,
    'readyAt': readyAt,
    'discovered': discovered,
    'pending': pending,
  };

  factory _GatePlacement.parse(Map<String, dynamic> data) {
    final marker = _reqString(data, 'marker', 'gate.marker', maxLength: 161);
    if (!RegExp(r'^[a-z0-9_]{1,80}/[a-z0-9_]{1,80}$').hasMatch(marker) ||
        data['discovered'] is! bool ||
        data['pending'] is! bool) {
      throw const FormatException('Invalid roaming Gate');
    }
    return _GatePlacement(
      marker,
      _reqInt(data, 'generation', 'gate.generation', 0, 2147483647),
      _reqInt(data, 'readyAt', 'gate.readyAt', 0, 253402300799),
      discovered: data['discovered'] as bool,
      pending: data['pending'] as bool,
    );
  }
}

extension GateTravel on GameSimulation {
  Iterable<TimedEntrance> get gateDefinitions =>
      EngineConfig.active?.entrances ?? const [];
  bool get hasGateJournal => EngineConfig.active?.hasGateJournal ?? false;
  int get _gateTime => _clock().millisecondsSinceEpoch ~/ 1000;

  TimedEntrance? activeEntrance(GateRank rank) {
    final definition = gateDefinitions.where((e) => e.rank == rank).firstOrNull;
    return definition == null ? null : _placedEntrance(definition);
  }

  TimedEntrance? _placedEntrance(TimedEntrance gate) {
    if (gate.pool.isEmpty) return gate;
    final state = _placements[gate.rank];
    if (state != null && (state.pending || state.readyAt > _gateTime)) {
      return null;
    }
    final point = state == null
        ? gate.pool.first
        : gate.pool.where((p) => p.key == state.marker).firstOrNull;
    if (point == null || !point.fits(_mapFor(point.map))) return null;
    return state == null ? gate : gate.at(point, state.generation);
  }

  bool gateDiscovered(GateRank rank) => _placements[rank]?.discovered ?? false;

  void _rotateEntrance(GateRank rank) {
    final gate = _gateConfig?.entrances
        .where((e) => e.rank == rank)
        .firstOrNull;
    if (gate == null || gate.pool.isEmpty) return;
    final old = _placements[rank];
    _placeNext(
      gate,
      old?.marker ?? gate.pool.first.key,
      (old?.generation ?? 0) + 1,
      _gateTime + gate.delay,
    );
  }

  void _placeNext(TimedEntrance gate, String previous, int turn, int readyAt) {
    final available = gate.pool
        .where((p) => p.key != previous && p.fits(_mapFor(p.map)))
        .toList();
    if (available.isEmpty) {
      // Keep the retired marker excluded until a compatible map is available.
      _placements[gate.rank] = _GatePlacement(
        previous,
        turn,
        max(readyAt, _gateTime + 5),
        pending: true,
      );
      return;
    }
    final total = available.fold<int>(0, (sum, point) => sum + point.weight);
    final random = Random(
      _clock().microsecondsSinceEpoch ^ turn ^ gate.rank.index,
    );
    var ticket = random.nextInt(total);
    for (final point in available) {
      ticket -= point.weight;
      if (ticket < 0) {
        _placements[gate.rank] = _GatePlacement(point.key, turn, readyAt);
        saveVersion++;
        return;
      }
    }
  }

  void _discoverGates() {
    for (final gate in gateDefinitions) {
      if (gate.pool.isEmpty) continue;
      final state = _placements[gate.rank];
      if (state != null &&
          state.readyAt <= _gateTime &&
          (state.pending ||
              !gate.pool.any((point) => point.key == state.marker))) {
        _placeNext(gate, state.marker, state.generation, _gateTime);
      }
      final current = _placedEntrance(gate);
      if (current == null || current.map != overworldRegionId) continue;
      final point = _overworldMap.spawnPoints[current.spawn]!;
      if (_guideArrival == gate.rank && !_within(point, 2)) {
        _guideArrival = null;
        saveVersion++;
      }
      if (!gateDiscovered(gate.rank) &&
          _within(point, 6) &&
          _overworldMap.clearCombatPath(playerX, playerY, point.x, point.y)) {
        final active = _placements[gate.rank] ??= _GatePlacement(
          gate.pool.first.key,
          0,
          0,
        );
        active.discovered = true;
        saveVersion++;
      }
    }
  }

  String? get nearbyGuide {
    if (overworldRegionId != cityMapId ||
        paused ||
        activeStoryTitle != null ||
        nearbyTravelDoor != null) {
      return null;
    }
    for (final entry in visibleNpcs) {
      final npc = entry.npc;
      if (!_insideNpcZones(
        npc,
        ZoneRole.trigger,
        fallback: _within(entry.point, npc.radius),
      )) {
        continue;
      }
      if (gateDefinitions.any(
        (g) => g.guide?.enabled == true && g.guide?.npcId == npc.prefab.id,
      )) {
        return npc.prefab.id;
      }
    }
    return null;
  }

  bool canAffordGuide(GateFare fare) =>
      (fare.currency == FareCurrency.silver ? economy.silver : economy.gold) >=
      fare.price;

  String? guideQuote(GateRank rank) {
    final gate = activeEntrance(rank);
    final fare = gate?.guide;
    if (gate == null ||
        fare == null ||
        !fare.enabled ||
        nearbyGuide != fare.npcId ||
        !isGateUnlocked(rank) ||
        !canAffordGuide(fare) ||
        _rideCount >= 2147483647) {
      return null;
    }
    final route = EngineConfig.active!.dungeons[rank]!;
    final dungeon = _mapPatch?.maps[route.mapId];
    if (dungeon == null || !route.fits(dungeon)) return null;
    final point = gate.pool.firstWhere(
      (p) => p.map == gate.map && p.spawn == gate.spawn,
    );
    return [
      mapRevision,
      EngineConfig.active!.revision,
      gate.id,
      point.key,
      point.arrival,
      fare.npcId,
      fare.currency.name,
      fare.price,
      _rideCount,
    ].join('|');
  }

  void _takeGuide(GateRank? rank, String? token) {
    if (rank == null || token == null || guideQuote(rank) != token) {
      _banner(AppLocale.t('guide_changed'));
      return;
    }
    final gate = activeEntrance(rank)!;
    final fare = gate.guide!;
    if (fare.currency == FareCurrency.silver) {
      economy.silver -= fare.price;
    } else {
      economy.gold -= fare.price;
    }
    _rideCount++;
    _guideArrival = rank;
    final placement = _placements[rank] ??= _GatePlacement(
      gate.pool.first.key,
      0,
      0,
    );
    placement.discovered = true;
    _landAtGate(gate);
    saveVersion++;
  }

  void _restoreGuideArrival() {
    final gate = activeEntrance(_guideArrival!);
    if (gate == null || gate.pool.isEmpty) {
      _guideArrival = null;
      return;
    }
    _landAtGate(gate);
  }

  void _landAtGate(TimedEntrance gate) {
    final spot = gate.pool.firstWhere(
      (p) => p.map == gate.map && p.spawn == gate.spawn,
    );
    _leaveCampMap();
    _overworldMapId = spot.map;
    final point = _overworldMap.spawnPoints[spot.arrival]!;
    playerX = point.x;
    playerY = point.y;
    _stopMovement();
  }
}
