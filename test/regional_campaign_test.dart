import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/entity.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  String read(String path) =>
      File('test/fixtures/solo_campaign/content/$path.json').readAsStringSync();
  final world = WorldMapPatch.parsePublished(read('maps/world'));
  final engine = EngineConfig.parse(read('gameplay/engine'));
  final now = DateTime.utc(2026, 12, 31);
  late GameSimulation sim;

  GameSimulation start() =>
      GameSimulation(clock: () => now)..applyMapPatch(world);

  setUp(() {
    GameCatalog.apply(GameCatalog.parse(read('gameplay/catalog')));
    EngineConfig.apply(engine);
    sim = start()..toggleAutoBattle();
  });
  tearDown(() {
    EngineConfig.clear();
    GameCatalog.clear();
  });

  void reload() {
    final save = sim.exportSaveJson();
    sim = start();
    expect(sim.importSaveJson(save), isTrue, reason: sim.lastImportError);
  }

  void walk(double x, double y, {bool fight = false}) {
    final map = sim.sceneMap.id;
    for (var i = 0; i < 500; i++) {
      if (sim.activeStoryTitle != null) break;
      if (sim.sceneMap.id != map || (fight && sim.enemies.isNotEmpty)) break;
      final dx = x - sim.playerX, dy = y - sim.playerY;
      if (dx * dx + dy * dy < 0.09) break;
      sim.applyCommand(GameCommand(type: CommandType.move, dx: dx, dy: dy));
      sim.tick(0.05);
    }
    sim.applyCommand(const GameCommand(type: CommandType.move));
    if (sim.activeStoryTitle != null ||
        map != sim.sceneMap.id ||
        (fight && sim.enemies.isNotEmpty)) {
      return;
    }
    expect(sim.playerX, closeTo(x, 0.3), reason: '$map to ($x,$y)');
    expect(sim.playerY, closeTo(y, 0.3), reason: '$map to ($x,$y)');
  }

  void spawn(String id, {bool fight = false}) {
    final point = sim.sceneMap.spawnPoints[id]!;
    walk(point.x, point.y, fight: fight);
  }

  void door(double x, double y, String map) {
    walk(x, y);
    sim.applyCommand(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    expect(sim.overworldRegionId, map);
  }

  void camp(String id) {
    final def = engine.camps[id]!;
    for (final clue in def.clues) {
      final p = sim.sceneMap.landmarks
          .singleWhere((m) => m.id == clue)
          .position;
      walk(p.x, p.y);
    }
    final kills = sim.enemiesSlain;
    spawn(def.packSpawns.first);
    expect(sim.activeCampId, id);
    for (var i = 0; i < 2400 && sim.activeCampId != null; i++) {
      // Move within aggro range when a later pack is across the camp.
      if (i % 100 == 99 && sim.enemies.isNotEmpty) {
        final enemy = sim.enemies.first;
        final dx = enemy.x - sim.playerX, dy = enemy.y - sim.playerY;
        if (dx * dx + dy * dy > 25) walk(enemy.x, enemy.y);
      }
      sim.tick(0.05);
    }
    expect(
      sim.seenStoryIds,
      contains('camp.$id'),
      reason: '$id: ${sim.enemiesSlain - kills} kills, ${sim.sceneMap.id}',
    );
  }

  void prepare({required bool useDrops}) {
    if (useDrops) sim.equipBestGear();
    while (sim.statPoints > 0) {
      sim.applyCommand(
        GameCommand(
          type: CommandType.allocateStat,
          statKey: sim.statPoints.isEven ? 'str' : 'vit',
        ),
      );
    }
  }

  void dungeon(GateRank rank, {bool rescue = false}) {
    final route = engine.dungeons[rank]!;
    final gate = sim.nearbyEntrance!;
    expect(gate.rank, rank);
    expect(sim.isGateUnlocked(rank), isTrue, reason: sim.gateLockSummary(rank));
    final keys = sim.economy.gateKeys;
    sim.applyCommand(GameCommand(type: CommandType.enterGate, gateRank: rank));
    expect(sim.phase, GamePhase.hub);
    expect(sim.economy.gateKeys, keys);
    final clears = sim.economy.gateClears[rank.name] ?? 0;
    sim.applyCommand(
      GameCommand(type: CommandType.enterGate, gateRank: rank, doorId: gate.id),
    );
    expect(sim.sceneMap.id, route.mapId);
    sim.dismissStory();
    for (final room in [...route.rooms, route.bossSpawnId]) {
      if (room == route.bossSpawnId) {
        spawn(route.checkpointId);
        if (rescue) {
          spawn(route.rescueId!);
          spawn(route.checkpointId);
        }
      }
      spawn(room, fight: true);
      expect(sim.enemies, isNotEmpty, reason: room);
      for (var i = 0; i < 2400 && sim.enemies.isNotEmpty; i++) {
        sim.tick(0.05);
        if (sim.phase == GamePhase.defeat) break;
      }
      expect(sim.phase, GamePhase.inDungeon, reason: room);
      for (final enemy in sim.enemies) {
        final clear = sim.sceneMap.clearCombatPath(
          sim.playerX,
          sim.playerY,
          enemy.x,
          enemy.y,
        );
        fail(
          '$room stalled at ${sim.playerX},${sim.playerY} against ${enemy.kind} '
          'at ${enemy.x},${enemy.y} HP ${enemy.hp}, clear path $clear',
        );
      }
      spawn(room);
    }
    spawn(route.exitId);
    expect(sim.phase, GamePhase.hub);
    expect(sim.economy.gateClears[rank.name], clears + 1);
    expect(sim.lastRunLoot, hasLength(rank.isSpecial ? 3 : 2));
    expect(sim.nearbyEntrance, isNull);
    sim.dismissStory();
  }

  void claim(String id) {
    sim.applyCommand(
      GameCommand(type: CommandType.claimQuestReward, questId: 'studio.$id'),
    );
    sim.dismissStory();
  }

  void ride(GateRank rank, int fare) {
    sim.resetOverworldPositionToCity();
    spawn('guide_post');
    sim.dismissStory();
    final gold = sim.economy.gold, keys = sim.economy.gateKeys;
    final token = sim.guideQuote(rank);
    expect(token, isNotNull);
    sim.applyCommand(
      GameCommand(type: CommandType.takeGuide, gateRank: rank, doorId: token),
    );
    expect(sim.economy.gold, gold - fare);
    expect(sim.economy.gateKeys, keys);
    reload();
    expect(sim.nearbyEntrance?.rank, rank);
    expect(sim.economy.gold, gold - fare);
  }

  for (final speed in [2.0, 16.0]) {
    test('map projectile at speed $speed applies a fixed impulse', () {
      sim.toggleAutoBattle();
      door(0, -24, 'wilderness_north');
      walk(6, 21);
      final guard = sim.enemies.first;
      sim.projectiles.add(
        Projectile(
          x: guard.x - speed * 0.05,
          y: guard.y,
          vx: speed,
          vy: 0,
          damage: 1,
          fromPlayer: true,
          colorHex: 0xFFFFFFFF,
        ),
      );
      sim.tick(0.05);
      expect(guard.vx, closeTo(2.5, 0.001));
      expect(guard.vy, 0);
    });
  }

  void endgame({required bool story, required bool guard, required bool useDrops}) {
    expect(sim.isGateUnlocked(GateRank.s), story);
    walk(0, 33);
    door(0, 47, 'shadow_forest');
    if (!story) camp('false_patrol');
    expect(sim.level, GateRank.s.unlockLevel);
    prepare(useDrops: useDrops);
    spawn('mirror');
    dungeon(GateRank.s);
    expect(sim.activeEntrance(GateRank.s)?.spawn, 'sun_mirror');
    expect(sim.isGateUnlocked(GateRank.red), isFalse);
    walk(0, -26);
    door(0, 37, 'watch_pass');
    if (story) {
      spawn('signal_keeper');
      expect(sim.claimedQuestIds, contains('studio.signals_lens'));
      sim.dismissStory();
      expect(sim.seenStoryIds, isNot(contains('camp.three_signals')));
    } else {
      camp('three_signals');
      walk(0, -14);
    }
    expect(sim.level, GateRank.red.unlockLevel);
    expect(sim.gateLockSummary(GateRank.red), isEmpty);
    prepare(useDrops: useDrops);
    spawn('breach');
    dungeon(GateRank.red);
    expect(sim.economy.redGatesCleared, 1);
    expect(sim.activeEntrance(GateRank.red)?.spawn, 'echo_breach');
    expect(sim.bestTowerFloor, 0);
    reload();
    expect(sim.isGateUnlocked(GateRank.red), isTrue);
    expect(sim.activeEntrance(GateRank.red)?.spawn, 'echo_breach');
    if (!story) {
      expect(sim.claimedQuestIds, isEmpty);
      expect(sim.seenStoryIds, isNot(contains('npc.signal.ilyas')));
      return;
    }
    spawn('memorial');
    expect(sim.claimedQuestIds, contains('studio.last_bell'));
    sim.dismissStory();
    final shards = sim.economy.shadowShards;
    claim(guard ? 'guard_road' : 'seal_road');
    reload();
    claim(guard ? 'seal_road' : 'guard_road');
    expect(sim.economy.shadowShards, shards + 8);
    expect(sim.isGateVisible('night_watch'), guard);
    expect(sim.isGateVisible('bell_garden'), !guard);
    door(guard ? 6 : -6, 12, guard ? 'watch_pass' : 'wilderness_north');
  }

  for (final (path, role, evolution) in [
    for (final path in ['explore', 'shelter', 'rush'])
      (path, HunterClass.monarch, SubEvolution.legionCommander),
    ('starter', HunterClass.assassin, SubEvolution.nightblade),
    ('starter', HunterClass.battlemage, SubEvolution.frostWeaver),
    ('starter', HunterClass.monarch, SubEvolution.legionCommander),
  ]) {
    test('fresh hunter walks E to Red through $path as ${role.name}', () {
      final story = path == 'shelter' || path == 'rush';
      final useDrops = path != 'starter';
      final starterIds = sim.equipped.values.map((item) => item.id).toSet();
      final rescue = path == 'rush';
      expect(sim.level, 0);
      door(0, -24, 'wilderness_north');
      camp('bell_camp');
      expect(sim.isGateUnlocked(GateRank.d), isFalse);
      spawn('patrol_ridge_gate');
      dungeon(GateRank.e);
      expect(sim.level, GateRank.d.unlockLevel);
      expect(sim.isGateUnlocked(GateRank.d), isTrue);
      prepare(useDrops: useDrops);
      spawn('deep_wood');
      dungeon(GateRank.d);
      door(-24, 4, 'watch_pass');
      door(0, -25, 'shadow_forest');
      camp('web_camp');
      expect(sim.level, GateRank.c.unlockLevel);
      expect(sim.isGateUnlocked(GateRank.c), isFalse);
      sim.applyCommand(
        GameCommand(
          type: CommandType.changeClass,
          hunterClass: role,
        ),
      );
      prepare(useDrops: useDrops);
      walk(0, 3);
      spawn('west_sluice');
      dungeon(GateRank.c);
      door(0, -37, 'sahara');
      if (story) {
        spawn('factor');
        expect(sim.activeStoryTitle, isNotNull);
        sim.dismissStory();
      }
      camp('dry_well');
      expect(sim.level, GateRank.b.unlockLevel);
      prepare(useDrops: useDrops);
      if (story) claim('road_well');
      if (rescue) {
        ride(GateRank.b, 40);
      } else {
        spawn('frozen_well');
      }
      dungeon(GateRank.b);
      camp('beacon_watch');
      expect(sim.level, GateRank.a.unlockLevel);
      expect(sim.isGateUnlocked(GateRank.a), isFalse);
      sim.applyCommand(
        GameCommand(
          type: CommandType.changeSubEvolution,
          subEvolution: evolution,
        ),
      );
      prepare(useDrops: useDrops);
      if (story) {
        claim('road_beacons');
        final keys = sim.economy.gateKeys;
        claim('road_$path');
        claim(rescue ? 'road_shelter' : 'road_rush');
        expect(sim.economy.gateKeys, keys + 1);
        walk(0, 18);
        door(rescue ? 10 : -10, 37, 'sahara');
        expect(sim.canUseCombatActions, rescue);
        expect(sim.playerX, rescue ? 18 : -26);
        if (!rescue) {
          camp('abandoned_kiln');
          final shards = sim.economy.shadowShards;
          claim('road_glass');
          claim('road_glass');
          expect(sim.economy.shadowShards, shards + 2);
          final gold = sim.economy.gold;
          for (final design in ['glass_mail', 'ash_cloak']) {
            sim.applyCommand(
              GameCommand(
                type: CommandType.craftGuaranteedGear,
                targetRarity: ItemRarity.epic,
                designId: design,
              ),
            );
            final piece = sim.inventory.first;
            expect(piece.designId, design);
            sim.applyCommand(
              GameCommand(type: CommandType.equipItem, itemId: piece.id),
            );
          }
          expect(sim.economy.gold, gold - 24);
          expect(sim.economy.shadowShards, shards);
          expect(sim.activeGearSets.single.defensePct, 12);
        }
        ride(GateRank.a, 60);
        expect(sim.isGateVisible('express_road'), rescue);
        expect(sim.isGateVisible('shelter_road'), !rescue);
      } else {
        spawn('ash_door');
      }
      dungeon(GateRank.a, rescue: rescue);
      expect(sim.bestTowerFloor, 0);
      expect(sim.claimedQuestIds, isNot(contains('studio.road_chart')));
      if (!story) {
        expect(sim.claimedQuestIds, isEmpty);
        expect(sim.seenStoryIds, isNot(contains('camp.abandoned_kiln')));
        endgame(story: false, guard: false, useDrops: useDrops);
        expect(sim.hunterClass, role);
        expect(sim.subEvolution, evolution);
        if (!useDrops) {
          expect(sim.equipped.values.map((item) => item.id).toSet(), starterIds);
        }
        return;
      }
      final before = sim.economy.gold;
      walk(0, 5);
      spawn('factor');
      final outcome = engine.systemMessages.singleWhere(
        (m) => m.id == (rescue ? 'road.witness' : 'road.chart'),
      );
      expect(
        sim.activeStoryBody,
        AppLocale.isAr ? outcome.bodyAr : outcome.bodyEn,
      );
      expect(sim.economy.gold, before + 60);
      sim.dismissStory();
      ride(GateRank.a, 60);
      expect(sim.nearbyEntrance?.spawn, 'glass_door');
      dungeon(GateRank.a);
      final repeat = sim.economy.gold;
      spawn('factor');
      expect(sim.economy.gold, repeat);
      expect(sim.economy.gateClears['a'], 2);
      endgame(story: true, guard: rescue, useDrops: useDrops);
    });
  }

  test('Red veteran route and exploration receipts survive rollback', () {
    sim.level = GateRank.red.unlockLevel;
    sim.economy.gateClears['s'] = GateRank.red.requiredPrevClears;
    expect(sim.isGateUnlocked(GateRank.red), isFalse);
    expect(
      sim.gateLockSummary(GateRank.red),
      contains(AppLocale.t('gate_req_tower', {'have': '0'})),
    );
    sim.bestTowerFloor = 30;
    expect(sim.isGateUnlocked(GateRank.red), isTrue);
    sim.bestTowerFloor = 0;
    sim.seenStoryIds.addAll(['trial.red', 'exit.shadow_citadel']);
    expect(sim.isGateUnlocked(GateRank.red), isTrue);
    EngineConfig.clear();
    reload();
    expect(sim.isGateUnlocked(GateRank.red), isFalse);
    EngineConfig.apply(engine);
    reload();
    expect(sim.isGateUnlocked(GateRank.red), isTrue);
    expect(sim.bestTowerFloor, 0);
  });

  void clearTower() {
    for (var i = 0; i < 50 && sim.phase == GamePhase.inDungeon; i++) {
      sim.enemies.clear();
      sim.tick(0.05);
    }
    expect(sim.phase, GamePhase.victory);
  }

  test('Tower resolves exceptions before ranges in either document order', () {
    final data = jsonDecode(read('gameplay/engine'));
    final bands = data['towerBands'] as Map<String, dynamic>;
    data['towerBands'] = Map.fromEntries(bands.entries.toList().reversed);
    final reversed = EngineConfig.parse(jsonEncode(data));
    for (final config in [engine, reversed]) {
      expect(config.towerBandAt(5)!.rank, GateRank.e);
      expect(config.towerBandAt(6)!.rank, GateRank.c);
      expect(config.towerBandAt(29)!.rank, GateRank.a);
      final exception = config.towerBandAt(30)!;
      expect(exception.rank, GateRank.s);
      expect(exception.seed, 312);
      expect(exception.healPercent, 8);
      expect(exception.lootRank, GateRank.red);
      expect(config.towerBandAt(31)!.arena, isNull);
    }
  });

  test('Scene Tower pins enemies, healing, boss and payout through a refresh', () {
    sim.currentTowerFloor = 30;
    sim.applyCommand(const GameCommand(type: CommandType.enterTowerFloor));
    expect(sim.sceneMap.id, 'lens_chamber');
    expect(sim.sceneObjects.map((o) => o.id), contains('west_standard'));
    expect(sim.inMappedGate, isFalse);
    expect(sim.visibleTravelDoors, isEmpty);
    expect(sim.playerY, 4);
    expect(sim.enemies.map((e) => e.x), [-5, 5, -5]);
    expect(sim.hazards, isEmpty);
    expect(sim.layout.seed, 312);
    EngineConfig.clear();
    sim.playerHp = sim.derived.maxHp * 0.5;
    while (sim.currentWave == 1 && sim.phase == GamePhase.inDungeon) {
      sim.enemies.clear();
      sim.tick(0.05);
    }
    expect(sim.playerHp, closeTo(sim.derived.maxHp * 0.58, 0.01));
    for (var i = 0; i < 10 && !sim.enemies.any((e) => e.kind.isBoss); i++) {
      sim.enemies.clear();
      sim.tick(0.05);
    }
    expect(sim.enemies.singleWhere((e) => e.kind.isBoss).y, -6);
    final gold = sim.economy.gold, shards = sim.economy.shadowShards;
    clearTower();
    sim.tick(0.05);
    expect(sim.economy.gold, gold + 600);
    expect(sim.economy.shadowShards, shards + 45);
    expect(sim.bestTowerFloor, 30);
    expect(sim.displayedTowerFloor, 30);
    expect(sim.currentTowerFloor, 31);
    expect(sim.economy.totalGatesCleared, 0);
    sim.enterTowerFloor();
    expect(sim.usesSceneMap, isFalse);
    expect(sim.currentRank, GateRank.red);
    sim.returnToHub();
    expect(sim.sceneMap.id, 'city_main');
    expect(sim.playerY, 0);
  });

  test('Tower defeat and voluntary retreat keep the floor and the return point', () {
    sim.playerX = 7;
    sim.currentTowerFloor = 30;
    final gold = sim.economy.gold;
    sim.enterTowerFloor();
    sim.projectiles.add(Projectile(
      x: sim.playerX, y: sim.playerY, vx: 0, vy: 0, damage: 1000000,
      fromPlayer: false, colorHex: 0,
    ));
    sim.tick(0.05);
    expect(sim.phase, GamePhase.defeat);
    expect(sim.bestTowerFloor, 0);
    sim.applyCommand(const GameCommand(type: CommandType.enterTowerFloor));
    expect(sim.sceneMap.id, 'lens_chamber');
    expect(sim.playerHp, sim.derived.maxHp);
    expect(sim.currentWave, 1);
    sim.applyCommand(const GameCommand(type: CommandType.returnHub));
    expect(sim.playerX, 7);
    expect(sim.sceneMap.id, 'city_main');
    expect(sim.economy.gold, gold);
    reload();
    expect(sim.currentTowerFloor, 30);
    expect(sim.bestTowerFloor, 0);
  });

  test('High floors cap stats and gear and remain valid v1 saves', () {
    sim.currentTowerFloor = 1000;
    sim.enterTowerFloor();
    expect(sim.currentRank, GateRank.a);
    expect(sim.hazards, isNotEmpty);
    expect(sim.enemies.first.maxHp, closeTo(EnemyKind.golem.baseHp * (0.8 + 60 * 0.28), 0.01));
    final silver = sim.economy.silver;
    clearTower();
    expect(sim.lastRunLoot.single.level, 80);
    expect(sim.economy.silver, silver + 45 + 80 * 18);
    expect(sim.bestTowerFloor, 1000);
    reload();
    expect(sim.currentTowerFloor, 1001);
    sim.currentTowerFloor = TowerBand.maxFloor;
    sim.enterTowerFloor();
    clearTower();
    reload();
    expect(sim.currentTowerFloor, TowerBand.maxFloor);
    expect(sim.bestTowerFloor, TowerBand.maxFloor);
  });

  test('Missing arena falls back safely and uncovered floors retain old rules', () {
    sim = GameSimulation()..currentTowerFloor = 30;
    sim.enterTowerFloor();
    expect(sim.usesSceneMap, isFalse);
    expect(sim.layout.pillars, isEmpty);
    expect(sim.enemies, isNotEmpty);
    sim.returnToHub();
    final data = jsonDecode(read('gameplay/engine'));
    data['towerBands'].remove('deep_forge');
    EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
    sim.currentTowerFloor = 1000;
    sim.enterTowerFloor();
    expect(sim.currentRank, GateRank.red);
    expect(sim.enemies, hasLength(10));
    clearTower();
    expect(sim.lastRunLoot.single.level, 1000);
  });

  test(
    'trial XP preserves earned points and a rollback cannot duplicate it',
    () {
      final cues = <String>[];
      final previous = GameSimulation.onSfx;
      addTearDown(() => GameSimulation.onSfx = previous);
      GameSimulation.onSfx = cues.add;
      final stats = sim.statPoints, skills = sim.skillPoints;
      sim.seenStoryIds.addAll([
        'exit.ridge_hollow',
        'camp.bell_camp',
        for (final clue in engine.camps['bell_camp']!.clues)
          'clue.bell_camp.$clue',
      ]);
      reload();
      expect(sim.level, 10);
      expect(sim.statPoints, stats + 30);
      expect(sim.skillPoints, skills + 5);
      expect(sim.isGateUnlocked(GateRank.d), isTrue);
      EngineConfig.clear();
      reload();
      expect(sim.isGateUnlocked(GateRank.d), isFalse);
      EngineConfig.apply(engine);
      reload();
      expect(sim.isGateUnlocked(GateRank.d), isTrue);
      expect(sim.level, 10);
      expect(sim.xp, 0);
      expect(cues, ['level_up']);
    },
  );

  test('older evidence pays once and a small XP cap preserves level locks', () {
    final source = jsonDecode(read('gameplay/engine'));
    source['waves']['e']['dungeon']['trialXp'] = 100;
    EngineConfig.apply(EngineConfig.parse(jsonEncode(source)));
    sim.seenStoryIds.addAll([
      'exit.ridge_hollow',
      'camp.bell_camp',
      for (final clue in engine.camps['bell_camp']!.clues)
        'clue.bell_camp.$clue',
    ]);
    reload();
    expect(sim.xp, 100);
    expect(sim.isGateUnlocked(GateRank.d), isFalse);
    EngineConfig.apply(engine);
    reload();
    expect(sim.xp, 100);
    expect(sim.level, 0);
  });
}
