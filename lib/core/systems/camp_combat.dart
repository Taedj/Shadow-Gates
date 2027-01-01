part of 'simulation.dart';

/// Only one pack owns the overworld combat actors at a time.
class _CampRun {
  _CampRun(this.def, this.source);

  final CampDef def;
  final EngineConfig source;
  int pack = 0;
  bool returning = false;
  bool engaged = false;
  bool alarmSilenced = false;
  bool alarmRaised = false;
  bool cleared = false;
  EnemyEntity? captain;
  final wanderTargets = <String, Vec2>{};
  final idleTimers = <String, double>{};
  final formationOffsets = <String, Vec2>{};

  int get reinforcements => pack == 0 && alarmRaised ? def.reinforcements : 0;

  bool isLastGuard(int spawned) {
    final encounter = def.encounter;
    if (encounter.bossId != null || pack != encounter.waves.length - 1) {
      return false;
    }
    return spawned == encounter.waves[pack].guardCount + reinforcements;
  }
}

extension _CampCombat on GameSimulation {
  bool _hasCampBriefing(QuestDef quest) {
    final scout = EngineConfig.active?.camps[quest.campId]?.scoutId;
    return scout == null || seenStoryIds.contains('npc.$scout');
  }

  bool _isSavedClue(String markerId) {
    final camps = EngineConfig.active?.camps.values;
    return camps != null &&
        camps.any(
          (camp) =>
              camp.mapId == overworldRegionId &&
              camp.clues.contains(markerId) &&
              seenStoryIds.contains('clue.${camp.id}.$markerId'),
        );
  }

  bool _clearShot(double x, double y, double toX, double toY) {
    return !usesSceneMap || sceneMap.clearCombatPath(x, y, toX, toY);
  }

  int _campProgress(String? id) {
    final camp = EngineConfig.active?.camps[id];
    if (camp == null) return 0;
    final clues = camp.clues.where(
      (key) => seenStoryIds.contains('clue.$id.$key'),
    );
    return clues.length + (seenStoryIds.contains('camp.$id') ? 1 : 0);
  }

  void _leaveCampMap() {
    _endCamp();
    _waitForExit.clear();
    if (phase == GamePhase.hub) {
      _recallAllShadows();
      corpses.clear();
      projectiles.clear();
      telegraphs.clear();
      combatEffects.clear();
      particles.clear();
      floatingTexts.clear();
      slashArcs.clear();
      afterImages.clear();
      dashTimer = 0;
    }
  }

  void _endCamp() {
    if (_camp == null) return;
    _camp = null;
    comboCount = 0;
    comboTimer = 0;
    hitStopTimer = 0;
    enemies.clear();
    projectiles.clear();
    telegraphs.clear();
    if (!_manualMoveHeld && autoBattleEnabled) _stopMovement();
  }

  void _recordCampClear(_CampRun run) {
    run.cleared = true;
    final camp = run.def;
    _waitForExit.add(camp.id);
    _campRespawns[camp.id] =
        (_clock().millisecondsSinceEpoch / 1000).ceil() + camp.respawnSeconds;
    final first = seenStoryIds.add('camp.${camp.id}');
    final defeatedCaptain = run.captain != null;
    _banner(AppLocale.t(first && defeatedCaptain ? 'camp_badge' : 'camp_cleared'));
  }

  void _checkCampSites(EngineConfig config) {
    final map = _overworldMap;
    for (final camp in config.camps.values) {
      if (map.id != camp.mapId) continue;
      final center = map.spawnPoints[camp.spawnId];
      if (center == null) continue;
      for (final marker in map.landmarks) {
        if (!camp.clues.contains(marker.id) ||
            !_within(marker.position, map.discoveryRadius)) {
          continue;
        }
        if (seenStoryIds.add('clue.${camp.id}.${marker.id}')) {
          saveVersion++;
          _banner(
            (AppLocale.isAr ? marker.nameAr : marker.nameEn) ??
                AppLocale.t(marker.labelKey),
          );
        }
      }
      if (!_within(center, camp.radius)) {
        _waitForExit.remove(camp.id);
        continue;
      }
      if (!canUseCombatActions ||
          _camp != null ||
          _waitForExit.contains(camp.id)) {
        continue;
      }
      final readyAt = _campRespawns[camp.id];
      if (readyAt != null && _clock().millisecondsSinceEpoch ~/ 1000 < readyAt) {
        continue;
      }
      // Independently delivered world and engine revisions can briefly disagree.
      if (!camp.fits(map)) continue;
      _campRespawns.remove(camp.id);
      _camp = _CampRun(camp, config);
      _spawnCursor = 0;
      _bossPatternIndex = 0;
      _bossEnragedBannerShown = false;
    }
  }

  void _tickCamps(double dt) {
    _updateCorpses(dt);
    final config = EngineConfig.active;
    final current = _camp;
    if (current != null &&
        (!identical(config, current.source) ||
            !_within(
              _overworldMap.spawnPoints[current.def.spawnId]!,
              current.def.radius + 3,
            ))) {
      _endCamp();
    }
    if (config != null && config.camps.isNotEmpty) _checkCampSites(config);
    if (!canUseCombatActions) {
      _endCamp();
      if (deployedShadows.isNotEmpty) _recallAllShadows();
      projectiles.clear();
      dashTimer = 0;
      return;
    }
    if (!_manualMoveHeld) {
      _manualMoveOverrideTimer = max(0, _manualMoveOverrideTimer - dt);
    }
    if (comboTimer > 0) {
      comboTimer -= dt;
      if (comboTimer <= 0) comboCount = 0;
    }
    final run = _camp;
    if (run != null) _advanceCamp(run, dt);
    if (_camp?.engaged == true && autoBattleEnabled) _runAutoBattle();
    if (shadows.isNotEmpty) _updateShadows(dt);
    if (_camp?.engaged == true) _updateEnemies(dt);
    _updateProjectiles(dt);
    if (_camp?.cleared == true && enemies.isEmpty) {
      _endCamp();
    }
    if (playerHp <= 0) {
      resetOverworldPositionToCity();
      _banner(AppLocale.t('camp_defeat'));
    }
  }

  void _engageCamp(_CampRun run) {
    if (run.engaged) return;
    run.engaged = true;
    if (run.pack == 0 && run.def.alarmId != null && !run.alarmSilenced) {
      run.alarmRaised = true;
      _banner(AppLocale.t('camp_alarm'));
    }
  }

  void _advanceCamp(_CampRun run, double dt) {
    final camp = run.def;
    final spawns = _overworldMap.spawnPoints;
    if (run.cleared && enemies.isEmpty) {
      _endCamp();
      return;
    }
    final alarm = campAlarm;
    if (alarm != null &&
        _within(alarm, 1.75) &&
        _clearShot(playerX, playerY, alarm.x, alarm.y)) {
      run.alarmSilenced = true;
      _banner(AppLocale.t('camp_silent'));
    }
    _fillAuthoredWave();
    if (enemies.isEmpty) {
      // A removed actor without a kill must never grant a clear.
      if (run.pack == camp.encounter.waves.length - 1) {
        _endCamp();
        return;
      }
      run.pack++;
      run.engaged = false;
      run.returning = false;
      run.wanderTargets.clear();
      run.idleTimers.clear();
      run.formationOffsets.clear();
      if (autoBattleEnabled && !_manualMoveHeld) _stopMovement();
      _spawnCursor = 0;
      _fillAuthoredWave();
    }
    if (run.engaged) return;
    if (enemies.any(
      (e) =>
          _dist(e.x, e.y, playerX, playerY) < 5 &&
          _clearShot(e.x, e.y, playerX, playerY),
    )) {
      _engageCamp(run);
      _fillAuthoredWave();
      return;
    }
    final campCenter = spawns[camp.spawnId]!;
    final patrol = camp.patrols[run.pack];
    if (patrol != null && run.captain == null) {
      final destination =
          spawns[run.returning ? camp.packSpawns[run.pack] : patrol]!;
      var reached = false;
      for (final e in enemies) {
        final offset = run.formationOffsets[e.id] ?? const Vec2(0, 0);
        final tx = destination.x + offset.x;
        final ty = destination.y + offset.y;
        final distance = _dist(e.x, e.y, tx, ty);
        if (distance < 0.45) {
          reached = true;
          e.isMoving = false;
          continue;
        }
        e.facingX = (tx - e.x) / distance;
        e.facingY = (ty - e.y) / distance;
        final step = min(distance, e.speed * dt);
        final next = _resolveActor(
          e.x,
          e.y,
          e.x + step * e.facingX,
          e.y + step * e.facingY,
          e.radius,
        );
        e.x = next.x;
        e.y = next.y;
        e.isMoving = true;
        e.animPhase += dt * 6.4;
      }
      if (reached) run.returning = !run.returning;
      _separateUnengagedCampEnemies();
      return;
    }
    _wanderCampEnemies(run, Vec2(campCenter.x, campCenter.y), dt);
    _separateUnengagedCampEnemies();
  }

  void _wanderCampEnemies(_CampRun run, Vec2 campCenter, double dt) {
    final wanderRadius = max(1.8, run.def.radius * 0.85);
    for (final e in enemies) {
      final idle = run.idleTimers[e.id] ?? 0;
      if (idle > 0) {
        run.idleTimers[e.id] = idle - dt;
        e.isMoving = false;
        e.animPhase += dt * 1.4;
        continue;
      }
      var target = run.wanderTargets[e.id];
      if (target == null || _dist(e.x, e.y, target.x, target.y) < 0.35) {
        target = _pickCampWanderPoint(campCenter, wanderRadius, e.x, e.y);
        run.wanderTargets[e.id] = target;
        // Pause briefly before starting the next stroll so packs feel alive.
        if (idle < 0) {
          run.idleTimers[e.id] = 0.0;
        }
      }
      final distance = _dist(e.x, e.y, target.x, target.y);
      if (distance < 0.35) {
        e.isMoving = false;
        run.wanderTargets.remove(e.id);
        run.idleTimers[e.id] = 1.0 + _rng.nextDouble() * 2.2;
        continue;
      }
      e.facingX = (target.x - e.x) / distance;
      e.facingY = (target.y - e.y) / distance;
      final step = min(distance, e.speed * 0.55 * dt);
      final next = _resolveActor(
        e.x,
        e.y,
        e.x + step * e.facingX,
        e.y + step * e.facingY,
        e.radius,
      );
      if (_dist(next.x, next.y, e.x, e.y) < step * 0.25) {
        // Blocked by terrain/edge: pause and pick a new wander point next.
        e.isMoving = false;
        run.wanderTargets.remove(e.id);
        run.idleTimers[e.id] = 0.8 + _rng.nextDouble() * 1.4;
      } else {
        e.x = next.x;
        e.y = next.y;
        e.isMoving = true;
        e.animPhase += dt * 4.2;
      }
    }
  }

  Vec2 _pickCampWanderPoint(
    Vec2 center,
    double maxRadius,
    double fromX,
    double fromY,
  ) {
    for (var attempt = 0; attempt < 10; attempt++) {
      final angle = _rng.nextDouble() * pi * 2;
      final dist = maxRadius * (0.2 + 0.8 * sqrt(_rng.nextDouble()));
      final cx = center.x + cos(angle) * dist;
      final cy = center.y + sin(angle) * dist;
      if (_clearShot(fromX, fromY, cx, cy)) return Vec2(cx, cy);
    }
    return center;
  }

  void _separateUnengagedCampEnemies() {
    for (var i = 0; i < enemies.length; i++) {
      final a = enemies[i];
      for (var j = i + 1; j < enemies.length; j++) {
        final b = enemies[j];
        var dx = b.x - a.x;
        var dy = b.y - a.y;
        var d = sqrt(dx * dx + dy * dy);
        final minDist = max(1.15, (a.radius + b.radius) * 1.35);
        if (d >= minDist) continue;
        if (d < 0.001) {
          final angle = (i * 2.39996 + j * 0.7) % (pi * 2);
          dx = cos(angle);
          dy = sin(angle);
          d = 1.0;
        }
        final push = (minDist - d) * 0.5;
        final nx = dx / d;
        final ny = dy / d;
        final nextA = _resolveActor(a.x, a.y, a.x - nx * push, a.y - ny * push, a.radius);
        final nextB = _resolveActor(b.x, b.y, b.x + nx * push, b.y + ny * push, b.radius);
        a.x = nextA.x;
        a.y = nextA.y;
        b.x = nextB.x;
        b.y = nextB.y;
      }
    }
  }

  void _spawnCampEnemy(
    _CampRun run,
    EnemyKind kind,
    EnemyTier tier,
    EnginePrefabDef? prefab, {
    required bool captain,
  }) {
    final camp = run.def;
    final spawns = _overworldMap.spawnPoints;
    final center = spawns[camp.spawnId]!;
    final anchor = spawns[captain ? camp.spawnId : camp.packSpawns[run.pack]]!;
    var sx = anchor.x;
    var sy = anchor.y;
    final hasOtherPackEnemy = !captain && enemies.isNotEmpty;
    if (hasOtherPackEnemy) {
      final spreadRadius = min(max(1.4, camp.radius * 0.45), 4.5);
      for (var attempt = 0; attempt < 12; attempt++) {
        final angle = _rng.nextDouble() * pi * 2;
        final dist = spreadRadius * (0.25 + 0.75 * sqrt(_rng.nextDouble()));
        final cx = anchor.x + cos(angle) * dist;
        final cy = anchor.y + sin(angle) * dist;
        if (_dist(cx, cy, center.x, center.y) > camp.radius * 0.9) continue;
        if (!_clearShot(anchor.x, anchor.y, cx, cy)) continue;
        if (enemies.any((e) => _dist(e.x, e.y, cx, cy) < 1.25)) continue;
        sx = cx;
        sy = cy;
        break;
      }
    }
    _spawnEnemy(
      kind,
      sx,
      sy,
      camp.rank.difficulty,
      tier: tier,
      prefab: prefab,
    );
    final spawned = enemies.last;
    if (!captain) {
      // Only offset patrol formation when multiple guards share the route.
      // Use deterministic per-enemy hashing so combat RNG stays untouched.
      final seed = spawned.id.hashCode & 0x7fffffff;
      if (hasOtherPackEnemy) {
        final fAngle = (seed % 360) * pi / 180;
        final fDist = 0.6 + ((seed >> 9) % 100) / 100 * 1.1;
        run.formationOffsets[spawned.id] =
            Vec2(cos(fAngle) * fDist, sin(fAngle) * fDist);
      }
      run.idleTimers[spawned.id] = ((seed >> 16) % 180) / 100;
    }
    if (captain) {
      run.captain = spawned;
      _banner(AppLocale.t('camp_captain'));
    }
  }

  Vec2 _resolveActor(
    double fromX,
    double fromY,
    double x,
    double y,
    double radius,
  ) {
    if (!usesSceneMap) return _resolveBoundsAndPillars(x, y, radius);
    final map = sceneMap;
    final next = map.move(fromX, fromY, x, y);
    if (!_clearShot(fromX, fromY, next.x, next.y)) return Vec2(fromX, fromY);
    final camp = _camp?.def;
    if (camp != null) {
      final p = map.spawnPoints[camp.spawnId]!;
      if (_dist(next.x, next.y, p.x, p.y) > camp.radius + 3) {
        return Vec2(fromX, fromY);
      }
    }
    return Vec2(next.x, next.y);
  }
}
