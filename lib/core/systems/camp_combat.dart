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
  EnemyEntity? captain;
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
    final camp = run.def;
    _waitForExit.add(camp.id);
    _campRespawns[camp.id] =
        (_clock().millisecondsSinceEpoch / 1000).ceil() + camp.respawnSeconds;
    final first = seenStoryIds.add('camp.${camp.id}');
    _banner(AppLocale.t(first ? 'camp_badge' : 'camp_cleared'));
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
    if (_camp?.captain != null && enemies.isEmpty) {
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
    if (run.captain != null && enemies.isEmpty) {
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
      run.pack++;
      run.engaged = false;
      run.returning = false;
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
    final patrol = camp.patrols[run.pack];
    if (patrol == null || run.captain != null) return;
    final destination =
        spawns[run.returning ? camp.packSpawns[run.pack] : patrol]!;
    for (final e in enemies) {
      final distance = _dist(e.x, e.y, destination.x, destination.y);
      if (distance < 0.35) {
        run.returning = !run.returning;
        break;
      }
      e.facingX = (destination.x - e.x) / distance;
      e.facingY = (destination.y - e.y) / distance;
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
  }

  void _spawnCampEnemy(
    _CampRun run,
    EnemyKind kind,
    EnemyTier tier,
    EnginePrefabDef? prefab, {
    required bool captain,
  }) {
    final camp = run.def;
    final spawn = _overworldMap
        .spawnPoints[captain ? camp.spawnId : camp.packSpawns[run.pack]]!;
    _spawnEnemy(
      kind,
      spawn.x,
      spawn.y,
      camp.rank.difficulty,
      tier: tier,
      prefab: prefab,
    );
    if (captain) {
      run.captain = enemies.last;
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
