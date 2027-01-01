part of 'simulation.dart';

/// Resume at the last cleared step. Defeated slots in the unfinished room
/// travel with the rewards so a retry cannot pay for the same kill twice.
class _DungeonSave {
  _DungeonSave({
    required this.rank,
    required this.mapId,
    required this.world,
    required this.engine,
    required this.origin,
    required this.x,
    required this.y,
    required this.seed,
    this.last = 'start',
    this.rescued = false,
  });

  final GateRank rank;
  final String mapId, origin;
  final int world, engine, seed;
  final double x, y;
  String last;
  bool rescued;
  final defeated = <int>{};

  Map<String, Object> toJson() => {
    'rank': rank.name,
    'mapId': mapId,
    'world': world,
    'engine': engine,
    'origin': origin,
    'x': x,
    'y': y,
    'seed': seed,
    'last': last,
    'rescued': rescued,
    if (defeated.isNotEmpty) 'defeated': defeated.toList(),
  };

  factory _DungeonSave.parse(Map<String, dynamic> raw) {
    String identifier(String key) {
      final id = _reqString(raw, key, 'dungeonRun.$key', maxLength: 80);
      if (!RegExp(r'^[a-z0-9_]+$').hasMatch(id)) {
        throw FormatException('Invalid dungeonRun.$key');
      }
      return id;
    }

    if (raw['rescued'] is! bool) {
      throw const FormatException('Invalid rescue state');
    }
    final saved = _DungeonSave(
      rank: _parseEnum(GateRank.values, identifier('rank'), 'dungeonRun.rank'),
      mapId: identifier('mapId'),
      origin: identifier('origin'),
      world: _reqInt(raw, 'world', 'dungeonRun.world', 1, 2147483647),
      engine: _reqInt(raw, 'engine', 'dungeonRun.engine', 1, 2147483647),
      seed: _reqInt(raw, 'seed', 'dungeonRun.seed', 0, 2147483647),
      x: _reqDouble(raw, 'x', 'dungeonRun.x', -256, 256),
      y: _reqDouble(raw, 'y', 'dungeonRun.y', -256, 256),
      last: identifier('last'),
      rescued: raw['rescued'] as bool,
    );
    final slots = raw['defeated'] ?? const [];
    // At most 100 regular enemies plus the optional mini-boss.
    if (slots is! List || slots.length > 101) {
      throw const FormatException('Invalid room kills');
    }
    for (final slot in slots) {
      if (slot is! int || slot < 0 || slot > 100 || !saved.defeated.add(slot)) {
        throw const FormatException('Invalid room slot');
      }
    }
    return saved;
  }
}

class _DungeonRun {
  _DungeonRun(this.route, this.map, this.save)
    : path = route.path,
      step = route.path.indexOf(save.last);

  final DungeonRoute route;
  final WorldMap map;
  final _DungeonSave save;
  final List<String> path;
  int step;
  bool fighting = false;

  String get next => path[step + 1];
  WorldPosition get target => map.spawnPoints[next]!;
  bool get atBoss => next == route.bossSpawnId;
  bool get atExit => next == route.exitId;
  WorldPosition? get rescue => save.rescued || step < route.rooms.length
      ? null
      : map.spawnPoints[route.rescueId];
  List<WorldPosition> get trail =>
      path.take(step + 2).map((id) => map.spawnPoints[id]!).toList();

  String get objective {
    if (atExit) return AppLocale.t('route_exit');
    if (atBoss) return AppLocale.t('route_boss');
    if (next == route.checkpointId) return AppLocale.t('route_fire');
    return AppLocale.t('route_room', {
      'n': '${step + 1}',
      'total': '${route.rooms.length}',
    });
  }
}

extension _DungeonCombat on GameSimulation {
  void _restoreRoute(_DungeonSave saved) {
    if (phase != GamePhase.hub) returnToHub();
    final origin = _mapFor(saved.origin);
    final world = _mapPatch;
    final config = EngineConfig.active;
    final route = config?.dungeons[saved.rank];
    final map = world?.maps[saved.mapId];
    final validOrigin =
        origin != null &&
        !origin.isDungeon &&
        origin.canPlaceEntrance(WorldPosition(saved.x, saved.y));
    if (validOrigin) {
      _overworldMapId = saved.origin;
      final point = origin.clampWalkable(saved.x, saved.y);
      playerX = point.x;
      playerY = point.y;
    } else {
      _moveToCitySpawn();
    }
    final entrance = activeEntrance(saved.rank);
    final marker = origin?.spawnPoints[entrance?.spawn];
    if (!validOrigin ||
        config == null ||
        world == null ||
        saved.engine != config.revision ||
        saved.world != world.revision ||
        entrance?.map != saved.origin ||
        marker == null ||
        !_within(marker, 2) ||
        route == null ||
        map == null ||
        !route.fits(map) ||
        !route.path.contains(saved.last) ||
        saved.last == route.exitId ||
        (saved.rescued &&
            (route.rescueId == null ||
                route.path.indexOf(saved.last) < route.rooms.length))) {
      economy.gateKeys = min(
        _maxSaveCurrency,
        economy.gateKeys + saved.rank.keyCost,
      );
      _banner(AppLocale.t('route_changed'));
      saveVersion++;
      return;
    }
    _gateConfig = config;
    _route = _DungeonRun(route, map, saved);
    _beginGate(saved.rank);
  }

  void _advanceRoute(_DungeonRun run) {
    bool reached(WorldPosition point, double radius) =>
        _within(point, radius) &&
        _clearShot(playerX, playerY, point.x, point.y);
    final rescue = run.rescue;
    if (rescue != null && reached(rescue, 2)) {
      run.save.rescued = true;
      saveVersion++;
      _banner(AppLocale.t('route_rescued'));
    }
    if (run.fighting) {
      if (!run.atBoss) _fillAuthoredWave();
      if (enemies.isNotEmpty) return;
      run.fighting = false;
      projectiles.clear();
      telegraphs.clear();
      if (autoBattleEnabled && !_manualMoveHeld) _stopMovement();
      playerHp = min(derived.maxHp, playerHp + derived.maxHp * 0.14);
      _finishRouteStep(run);
      return;
    }
    final point = run.target;
    if (run.atExit) {
      if (!reached(point, 2)) return;
      // An older checkpoint can predate the inventory reservation at entry.
      if (!_hasGearSpace(GameSimulation._gateRolls(run.save.rank))) return;
      seenStoryIds.add('exit.${run.map.id}');
      if (run.save.rescued) seenStoryIds.add('rescue.${run.map.id}');
      _handleVictory();
      _rotateEntrance(run.save.rank);
      final config = _gateConfig;
      returnToHub();
      _settleTrials(config);
      return;
    }
    if (run.next == run.route.checkpointId) {
      if (reached(point, 2)) {
        playerHp = derived.maxHp;
        playerMp = derived.maxMp;
        _finishRouteStep(run);
        _banner(AppLocale.t('route_saved'));
      }
      return;
    }
    if (!reached(point, 4.5)) return;
    run.fighting = true;
    currentWave = run.step + 1;
    if (!run.atBoss) {
      _spawnWave(currentWave);
      return;
    }
    if (run.save.defeated.contains(0)) return;
    final id = _encounter!.bossId!;
    final prefab = _gateConfig!.prefabs[id];
    _spawnEnemy(
      EngineConfig.enemyKind(id, prefab),
      point.x,
      point.y,
      currentRank.difficulty * 1.15,
      prefab: prefab,
      roomSlot: 0,
      tier: currentRank == GateRank.red ? EnemyTier.sovereign : EnemyTier.boss,
    );
    _banner(AppLocale.t('b_boss_detected'));
  }

  void _finishRouteStep(_DungeonRun run) {
    run.save.defeated.clear();
    run.save.last = run.next;
    run.step++;
    saveVersion++;
  }

  bool _reportToScout(String id) {
    final config = EngineConfig.active;
    if (config == null ||
        !config.dungeons.values.any((route) => route.scoutId == id)) {
      return false;
    }
    for (final q in availableQuests) {
      if (q.metric != QuestMetric.reportDungeon ||
          claimedQuestIds.contains(q.id)) {
        continue;
      }
      final route = config.dungeons[q.gateRank]!;
      if (route.scoutId != id ||
          !seenStoryIds.contains('exit.${route.mapId}')) {
        continue;
      }
      seenStoryIds.add('report.${q.id}');
      _claimQuestReward(q.id);
      if (!claimedQuestIds.contains(q.id)) {
        seenStoryIds.remove('report.${q.id}');
        return true;
      }
      seenStoryIds.add('npc.$id');
      _stopMovement();
      saveVersion++;
      return true;
    }
    return false;
  }
}
