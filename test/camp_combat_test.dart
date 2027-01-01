import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  const root = 'test/fixtures/solo_campaign/content';
  final world = File('$root/maps/world.json').readAsStringSync();
  final engine = File('$root/gameplay/engine.json').readAsStringSync();
  final config = EngineConfig.parse(engine);
  final quest = config.quests.singleWhere((q) => q.campId == 'bell_camp');
  final claim = GameCommand(
    type: CommandType.claimQuestReward,
    questId: quest.id,
  );
  final patch = WorldMapPatch.parsePublished(world);
  late GameSimulation sim;
  late DateTime now;

  setUp(() {
    EngineConfig.apply(config);
    now = DateTime.utc(2026, 12, 30, 12);
    sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
  });
  tearDown(EngineConfig.clear);

  void walk(double x, double y) {
    for (var i = 0; i < 300; i++) {
      final dx = x - sim.playerX, dy = y - sim.playerY;
      if (sqrt(dx * dx + dy * dy) < 0.22) break;
      sim.applyCommand(GameCommand(type: CommandType.move, dx: dx, dy: dy));
      sim.tick(0.05);
    }
    sim.applyCommand(const GameCommand(type: CommandType.move));
    expect(sim.playerX, closeTo(x, 0.22));
    expect(sim.playerY, closeTo(y, 0.22));
  }

  void scout() {
    sim.playerX = -3;
    sim.playerY = -4;
    sim.tick(0.05);
    expect(sim.activeStoryTitle, isNotNull);
    sim.dismissStory();
    expect(sim.availableQuests.map((q) => q.id), contains(quest.id));
  }

  void travelNorth() {
    walk(0, -24);
    sim.applyCommand(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    expect(sim.overworldRegionId, 'wilderness_north');
  }

  void at(double x, double y) {
    sim.playerX = x;
    sim.playerY = y;
    sim.tick(0.05);
  }

  for (final singlePack in [true, false]) {
    test('camp without captain clears after queued guards (single pack: $singlePack)', () {
      final draft = jsonDecode(engine);
      final camp = draft['camps']['bell_camp'];
      camp['captainEnabled'] = false;
      if (singlePack) camp['waves'] = [camp['waves'][0]];
      camp['waves'].last['maxAlive'] = 1;
      final custom = EngineConfig.parse(jsonEncode(draft));
      custom.checkWorld(patch.maps);
      EngineConfig.apply(custom);
      expect(custom.camps['bell_camp']!.encounter.bossId, isNull);
      expect(custom.encounters[GateRank.e]!.bossId, isNotNull);
      scout();
      travelNorth();
      walk(0, 26);
      walk(10, 22);
      expect(sim.activeCampId, 'bell_camp');
      expect(sim.questProgress(quest), 3);
      sim.autoBattleEnabled = true;
      for (var i = 0; i < 1800 && sim.activeCampId != null; i++) {
        expect(sim.activeBoss, isNull);
        sim.tick(0.05);
      }
      expect(sim.activeCampId, isNull);
      expect(sim.enemiesSlain, singlePack ? 3 : 7);
      expect(sim.statusBanner, AppLocale.t('camp_cleared'));
      expect(sim.questProgress(quest), quest.target);
      final gold = sim.economy.gold;
      sim.applyCommand(claim);
      sim.dismissStory();
      expect(sim.economy.gold, gold + 18);
      final save = sim.exportSaveJson();
      sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
      expect(sim.importSaveJson(save), isTrue);
      sim.applyCommand(claim);
      expect(sim.economy.gold, gold + 18);
      travelNorth();
      at(10, 22);
      expect(sim.activeCampId, isNull);
      now = now.add(const Duration(seconds: 120));
      at(10, 22);
      expect(sim.activeCampId, 'bell_camp');
    });
  }

  test('camp captain is enabled by default and needs a boolean override', () {
    expect(config.camps['bell_camp']!.encounter.bossId, isNotNull);
    final draft = jsonDecode(engine);
    draft['camps']['bell_camp']['captainEnabled'] = 'false';
    expect(() => EngineConfig.parse(jsonEncode(draft)), throwsFormatException);
  });

  for (final silent in [true, false]) {
    test(
      silent
          ? 'scout route silences the bell'
          : 'free roam before the scout earns the same badge',
      () {
        expect(sim.availableQuests, isNot(contains(quest)));
        if (silent) scout();
        travelNorth();
        walk(0, 26);
        expect(sim.questProgress(quest), 3);
        expect(sim.activeCampId, isNull);
        if (silent) {
          walk(18, 26);
          walk(18, 21);
          expect(sim.activeCampId, 'bell_camp');
          expect(sim.campAlarm, isNull);
          expect(sim.enemies.single.kind, EnemyKind.goblin);
        }
        walk(10, 22);
        expect(sim.enemies.length, silent ? 1 : 2);
        final kills = silent ? 5 : 7;
        sim.autoBattleEnabled = true;
        var sawCaptain = false;
        final kinds = <EnemyKind>{};
        for (var i = 0; i < 1800 && sim.activeCampId != null; i++) {
          expect(sim.enemies.length, lessThanOrEqualTo(2));
          kinds.addAll(sim.enemies.map((e) => e.kind));
          if (sim.activeBoss != null) {
            sawCaptain = true;
            expect(sim.enemies, hasLength(1));
            expect(sim.enemiesSlain, kills);
            expect(sim.questProgress(quest), 3);
          }
          sim.tick(0.05);
        }
        expect(
          sawCaptain,
          isTrue,
          reason: '${sim.enemiesSlain} kills at ${sim.playerX},${sim.playerY}',
        );
        expect(
          kinds,
          containsAll([
            EnemyKind.goblin,
            EnemyKind.archer,
            EnemyKind.brute,
            EnemyKind.boss,
          ]),
        );
        expect(sim.enemiesSlain, kills + 1);
        expect(sim.activeCampId, isNull);
        expect(sim.questProgress(quest), 4);
        expect(sim.economy.totalGatesCleared, 0);
        expect(sim.bestTowerFloor, 0);
        final gold = sim.economy.gold;
        if (!silent) {
          sim.applyCommand(claim);
          expect(sim.economy.gold, gold);
        }
        final saved = sim.exportSaveJson();
        final respawn = jsonDecode(saved)['campRespawns']['bell_camp'];
        expect(respawn, now.millisecondsSinceEpoch ~/ 1000 + 120);
        sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
        expect(sim.importSaveJson(saved), isTrue);
        expect(sim.questProgress(quest), quest.target);
        if (!silent) scout();
        sim.applyCommand(claim);
        expect(sim.activeStoryBody, isNotNull);
        sim.dismissStory();
        expect(sim.economy.gold, gold + 18);
        final complete = sim.exportSaveJson();
        EngineConfig.clear();
        sim = GameSimulation(clock: () => now)..applyMapPatch(patch);
        expect(sim.importSaveJson(complete), isTrue);
        EngineConfig.apply(config);
        sim.applyCommand(claim);
        expect(sim.economy.gold, gold + 18);
        travelNorth();
        expect(
          sim.visibleMapLandmarks.map((m) => m.id),
          contains('landmark_4'),
        );
        at(10, 22);
        expect(sim.enemies, isEmpty);
        now = now.add(const Duration(seconds: 120));
        at(10, 22);
        expect(sim.activeCampId, 'bell_camp');
        expect(sim.questProgress(quest), 4);
        for (var i = 0; i < 1800 && sim.activeCampId != null; i++) {
          sim.tick(0.05);
        }
        expect(sim.overworldRegionId, 'wilderness_north');
        expect(sim.activeCampId, isNull);
        now = now.add(const Duration(seconds: 121));
        sim.tick(0.05);
        expect(sim.enemies, isEmpty);
        final repeatGold = sim.economy.gold;
        sim.applyCommand(claim);
        expect(sim.economy.gold, repeatGold);
        at(0, 28);
        at(10, 22);
        expect(sim.activeCampId, 'bell_camp');
      },
    );
  }

  test('patrol follows its route until engaged, retreat resets and death returns to city', () {
    travelNorth();
    at(4, 17);
    final guard = sim.enemies.single;
    expect(guard.x, greaterThan(9));
    expect(guard.y, 22);
    expect(sim.campAlarm, isNotNull);
    at(10, 22);
    expect(sim.enemies, hasLength(2));
    at(0, 30);
    expect(sim.activeCampId, isNull);
    expect(sim.enemies, isEmpty);
    expect(sim.projectiles, isEmpty);
    at(4, 17);
    expect(sim.campAlarm, isNotNull);
    sim.playerHp = 1;
    at(9, 22);
    for (var i = 0; i < 100 && sim.activeCampId != null; i++) {
      sim.tick(0.05);
    }
    expect(sim.overworldRegionId, 'city_main');
    expect(sim.playerHp, sim.derived.maxHp);
    expect(sim.seenStoryIds, isNot(contains('camp.bell_camp')));
  });

  test('an unrelated boss and repeat clue visits cannot complete the camp', () {
    // A legacy arena clear before upgrading cannot earn a camp badge.
    EngineConfig.clear();
    sim = GameSimulation();
    sim.enterGate(GateRank.e);
    sim.dismissStory();
    sim.debugClearWave();
    sim.tick(0.05);
    sim.returnToHub();
    sim.dismissStory();
    expect(sim.enemiesSlain, greaterThan(0));
    EngineConfig.apply(config);
    expect(sim.questProgress(quest), 0);
    sim.applyMapPatch(patch);
    travelNorth();
    at(0, 26);
    at(0, 26);
    expect(sim.questProgress(quest), 1);
    expect(sim.importSaveJson(sim.exportSaveJson()), isTrue);
    expect(sim.questProgress(quest), 1);
  });

  test('shadows wait for engagement and map travel clears field actors', () {
    travelNorth();
    at(4, 17);
    final shadow = ShadowUnit(
      id: 'sh_1',
      name: 'Ash',
      sourceKind: EnemyKind.archer,
      rank: GateRank.e,
      damage: 200,
      maxHp: 100,
      x: 9,
      y: 22,
    )..deployed = true;
    sim.shadows.add(shadow);
    for (var i = 0; i < 30; i++) {
      sim.tick(0.05);
    }
    expect(sim.enemies.single.hp, sim.enemies.single.maxHp);
    expect(sim.projectiles, isEmpty);
    at(10, 22);
    for (var i = 0; i < 150 && sim.enemiesSlain == 0; i++) {
      sim.tick(0.05);
    }
    expect(sim.enemiesSlain, greaterThan(0));
    at(0, 46);
    sim.applyCommand(
      GameCommand(
        type: CommandType.travelDoor,
        doorId: sim.nearbyTravelDoor!.id,
      ),
    );
    expect(sim.overworldRegionId, 'city_main');
    expect(sim.shadows.single.deployed, isFalse);
    expect(sim.corpses, isEmpty);
    expect(sim.projectiles, isEmpty);
  });

  for (final role in ['solid', 'no_combat']) {
    test('a $role wall blocks melee, projectiles and auto engagement', () {
      final data = jsonDecode(world);
      data['maps']['wilderness_north']['solids'] = [
        {
          'type': 'wall',
          'points': [
            [8, 15],
            [8, 25],
          ],
          'radius': 0.1,
          'role': role,
          if (role == 'no_combat') 'gameplay': true,
        },
      ];
      final map = WorldMapPatch.parsePublished(jsonEncode(data));
      config.checkWorld(map.maps);
      sim.applyMapPatch(map);
      travelNorth();
      at(7.4, 22);
      final guard = sim.enemies.single;
      for (final skill in [
        SkillId.slash,
        SkillId.monarchBurst,
        SkillId.storm,
      ]) {
        sim.applyCommand(GameCommand(type: CommandType.skill, skill: skill));
      }
      sim.autoBattleEnabled = true;
      for (var i = 0; i < 70; i++) {
        sim.tick(0.05);
      }
      expect(guard.hp, guard.maxHp);
      expect(sim.playerHp, sim.derived.maxHp);
      expect(sim.playerX, 7.4);
      expect(sim.campAlarm, isNotNull);
      if (role == 'no_combat') {
        at(8, 22);
        expect(sim.canUseCombatActions, isFalse);
        expect(sim.enemies, isEmpty);
      }
    });
  }

  test(
    'invalid timers fail atomically and invalid references block activation',
    () {
      final before = sim.exportSaveJson();
      final bad = jsonDecode(before)..['campRespawns'] = {'bell_camp': -1};
      expect(sim.importSaveJson(jsonEncode(bad)), isFalse);
      expect(sim.exportSaveJson(), before);
      final draft = jsonDecode(engine);
      final camp = draft['camps']['bell_camp'];
      camp['radius'] = 3;
      expect(
        () => EngineConfig.parse(jsonEncode(draft)).checkWorld(patch.maps),
        throwsFormatException,
      );
      camp['scoutId'] = 'patrol.lookout';
      expect(
        () => EngineConfig.parse(jsonEncode(draft)),
        throwsFormatException,
      );
    },
  );

  test(
    'unengaged camp monsters spawn spread apart and wander/idle within radius',
    () {
      final draft = jsonDecode(engine);
      final camp = draft['camps']['bell_camp'];
      camp['waves'][0]['maxAlive'] = 3;
      camp['waves'][0]['enemies'] = [
        {'id': 'goblin', 'count': 3},
      ];
      camp['waves'][0].remove('patrolId');
      final custom = EngineConfig.parse(jsonEncode(draft));
      custom.checkWorld(patch.maps);
      EngineConfig.apply(custom);

      travelNorth();
      final bellCamp = custom.camps['bell_camp']!;
      final center = patch.maps['wilderness_north']!.spawnPoints[bellCamp.spawnId]!;
      // Enter camp edge far enough (> 5 units from center/pack) so enemies stay unengaged.
      sim.playerX = center.x - 8.5;
      sim.playerY = center.y;
      sim.tick(0.05);
      expect(sim.activeCampId, 'bell_camp');
      expect(sim.enemies.length, greaterThanOrEqualTo(2));

      // Verify enemies did not spawn stacked on the exact same pixel.
      final initial = sim.enemies.map((e) => (e.x, e.y)).toList();
      final pairDist = sqrt(
        pow(initial[1].$1 - initial[0].$1, 2) +
            pow(initial[1].$2 - initial[0].$2, 2),
      );
      expect(pairDist, greaterThan(0.5));

      // Advance simulation while unengaged: monsters should move inside camp radius.
      for (var i = 0; i < 80; i++) {
        sim.tick(0.05);
        for (final e in sim.enemies) {
          final fromCenter = sqrt(
            pow(e.x - center.x, 2) + pow(e.y - center.y, 2),
          );
          expect(fromCenter, lessThanOrEqualTo(custom.camps['bell_camp']!.radius + 3));
        }
      }
      final moved = sim.enemies.asMap().entries.any((entry) {
        final (ox, oy) = initial[entry.key];
        return sqrt(pow(entry.value.x - ox, 2) + pow(entry.value.y - oy, 2)) > 0.2;
      });
      expect(moved, isTrue);
    },
  );
}
