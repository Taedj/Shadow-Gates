import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/dev_bundle_documents.dart';
import 'package:shadow_gates/core/models/engine_config.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/engine_sync.dart';

void main() {
  tearDown(() {
    EngineConfig.clear();
    GameCatalog.clear();
  });

  group('EngineConfig & EngineSync', () {
    final patrol = File('test/fixtures/solo_campaign/content/gameplay/engine.json')
        .readAsStringSync();

    test('rank quest imports earlier clears and rejects an invalid update', () async {
      final veteran = GameSimulation()
        ..level = 47
        ..hunterClass = HunterClass.monarch
        ..subEvolution = SubEvolution.soulReaper
        ..bestTowerFloor = 30
        ..currentTowerFloor = 31;
      veteran.economy
        ..gold = 900
        ..silver = 225
        ..totalGatesCleared = 8
        ..gateClears['d'] = 8;
      final legacy = veteran.exportSaveJson();
      final invalid = jsonDecode(patrol);
      invalid['revision']++;
      invalid['quests'][0]['gateRank'] = 'z';
      final sync = EngineSync(
        cachedJson: patrol,
        persistJson: (_) async => fail('Invalid draft replaced the cache'),
        fetchText: (_) async => jsonEncode(invalid),
      );
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      final quest = EngineConfig.active!.quests.singleWhere((q) => q.id == 'studio.patrol_report');
      final restored = GameSimulation();
      expect(restored.importSaveJson(legacy), isTrue);
      expect(jsonDecode(restored.exportSaveJson()), jsonDecode(legacy));
      expect(restored.questProgress(quest), 0);
      veteran.economy.gateClears['e'] = 1;
      veteran.economy.totalGatesCleared++;
      expect(restored.importSaveJson(veteran.exportSaveJson()), isTrue);
      expect(restored.questProgress(quest), 1);
      final claim = GameCommand(type: CommandType.claimQuestReward, questId: quest.id);
      restored.applyCommand(claim);
      expect(restored.economy.gold, 912);
      EngineConfig.clear();
      final rollback = GameSimulation();
      expect(rollback.importSaveJson(restored.exportSaveJson()), isTrue);
      expect(rollback.availableQuests.any((q) => q.id == quest.id), isFalse);
      EngineConfig.apply(sync.config!);
      rollback.applyCommand(claim);
      expect(rollback.economy.gold, 912);
    });

    test('rejected Gate entry keeps Tower combat and rewards isolated', () {
      final config = EngineConfig.parse(patrol);
      EngineConfig.apply(config);
      final sim = GameSimulation()..enterTowerFloor();
      sim.enterGate(GateRank.red);
      expect(sim.playArea, PlayArea.tower);
      sim.debugClearWave();
      sim.tick(0.05);
      expect(sim.bestTowerFloor, 1);
      expect(sim.questProgress(config.quests.first), 0);
      expect(sim.economy.totalGatesCleared, 0);
      sim.returnToHub();
      expect(sim.inTowerMode, isFalse);
      expect(sim.playArea, PlayArea.overworld);
    });

    final authored = File('test/fixtures/engine/encounter.json').readAsStringSync();
    final gameplay = File('test/fixtures/engine/gameplay.json').readAsStringSync();
    final economy = File('test/fixtures/engine/economy.json').readAsStringSync();

    test('named classes and set gear restore bonuses after a catalog rollback', () {
      final catalog = GameCatalog.parse(File('test/fixtures/engine/designs.json').readAsStringSync());
      GameCatalog.apply(catalog);
      final sim = GameSimulation()..level = 11;
      const choose = GameCommand(type: CommandType.changeClass,
          hunterClass: HunterClass.monarch, designId: 'warden');
      sim.applyCommand(choose);
      expect(sim.hunterClass, HunterClass.novice);
      sim.level = 12;
      sim.applyCommand(GameCommand.fromJson(choose.toJson()));
      expect(sim.className, AppLocale.isAr ? 'الحارس' : 'Warden');
      final gold = sim.economy.gold;
      sim.economy.shadowShards = 5;
      for (final id in ['missing', 'blade', 'ring']) {
        sim.applyCommand(GameCommand(type: CommandType.craftGuaranteedGear,
            targetRarity: ItemRarity.epic, designId: id));
        if (id == 'missing') {
          expect(sim.economy.gold, gold);
          continue;
        }
        final item = sim.inventory.first;
        expect(item.qualityPct, 120);
        expect(item.enhanced().designId, id);
        sim.applyCommand(GameCommand(type: CommandType.equipItem, itemId: item.id));
      }
      expect(sim.economy.gold, gold - 24);
      expect(sim.activeGearSets.single.pieces, 2);
      final stats = sim.derived;
      final save = sim.exportSaveJson();
      GameCatalog.clear();
      final restored = GameSimulation();
      expect(restored.importSaveJson(save), isTrue);
      expect(restored.classDesignId, 'warden');
      expect(restored.hunterClass, HunterClass.monarch);
      expect(restored.activeGearSets, isEmpty);
      expect(restored.equipped[EquipmentSlot.weapon]!.displayName, 'Gleam');
      expect(restored.derived.attack * 1.15, closeTo(stats.attack, 1e-6));
      expect(restored.derived.defense * 1.2, closeTo(stats.defense, 1e-6));
      GameCatalog.apply(catalog);
      restored.tick(0);
      expect(restored.derived.defense, stats.defense);
      expect(restored.derived.attack, stats.attack);
      expect(restored.equipped[EquipmentSlot.weapon]!.displayName, AppLocale.isAr ? 'الوميض' : 'Gleam');
    });

    test('timed entrance closes, rejects stale taps and returns to its overworld position', () {
      final data = jsonDecode(authored);
      final gate = data['waves']['e'];
      gate['entrance'] = {'mapId': 'city_main', 'spawnId': 'plaza', 'openSeconds': 5, 'closedSeconds': 2};
      gate['layout'] = 'lanes';
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      final sim = GameSimulation();
      final routes = WorldMapPatch.parsePublished(
          File('test/fixtures/engine/portal_routes.json').readAsStringSync());
      final overlap = jsonDecode(jsonEncode(data));
      overlap['waves']['e']['entrance']['spawnId'] = 'north_gate_arrival';
      final conflicting = EngineConfig.parse(jsonEncode(overlap));
      expect(() => conflicting.checkWorld(routes.maps), throwsFormatException);
      EngineConfig.apply(conflicting);
      sim.applyMapPatch(routes);
      expect(sim.visibleEntrances, isEmpty);
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      final point = (sim.playerX, sim.playerY);
      const command = GameCommand(type: CommandType.enterGate, gateRank: GateRank.e, doorId: 'timed.e');
      expect(sim.nearbyEntrance?.id, 'timed.e');
      for (var i = 0; i < 101; i++) {
        sim.tick(0.05);
      }
      expect(sim.visibleEntrances, isEmpty);
      final keys = sim.economy.gateKeys;
      sim.applyCommand(command);
      expect(sim.phase, GamePhase.hub);
      expect(sim.economy.gateKeys, keys);
      for (var i = 0; i < 40; i++) {
        sim.tick(0.05);
      }
      sim.applyCommand(command);
      expect(sim.phase, GamePhase.inDungeon);
      expect(sim.layout.pillars, hasLength(6));
      expect(sim.layout.seed, 47);
      sim.returnToHub();
      expect((sim.playerX, sim.playerY), point);
      gate['layout'] = 'open';
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      sim.enterGate(GateRank.e);
      expect(sim.layout.pillars, isEmpty);
    });

    test('map visit and counter events serialize receipts and wait for reward capacity', () {
      final data = jsonDecode(gameplay);
      data['prefabs'] = {};
      data['systemMessages'][0].addAll({'eventTrigger': 'map', 'eventMap': 'city_main',
        'eventGold': 100, 'eventKeys': 2});
      data['systemMessages'][1].addAll({'eventTrigger': 'level', 'eventTarget': 5, 'eventGold': 7});
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      final sim = GameSimulation();
      final gold = sim.economy.gold, keys = sim.economy.gateKeys;
      sim.economy.gold = 1000000000;
      sim.tick(0.05);
      expect(sim.activeStoryTitle, isNull);
      expect(sim.economy.gateKeys, keys);
      sim.economy.gold = gold;
      sim.tick(0.05);
      expect(sim.activeStoryBody, contains('+100'));
      final restored = GameSimulation();
      expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
      restored.tick(0.05);
      expect(restored.activeStoryTitle, isNull);
      expect(restored.economy.gateKeys, keys + 2);
      restored.level = 5;
      restored.tick(0.05);
      expect(restored.activeStoryBody, contains('+7'));
      restored.dismissStory();
      restored.tick(0.05);
      expect(restored.economy.gold, gold + 107);
      expect(restored.activeStoryTitle, isNull);
    });

    test('active encounters inherit parent changes and retain overrides after retirement', () {
      final data = jsonDecode(authored);
      final parent = data['prefabs']['enemy.bow'];
      parent['retired'] = true;
      parent['speed'] = 4;
      parent['baseHp'] = 99;
      final scout = EngineConfig.parse(jsonEncode(data)).prefabs['enemy.scout']!;
      expect(scout.speed, 4);
      expect(scout.baseHp, 90);
      expect(scout.behavior, 'archer');
      data['prefabs']['enemy.archer'] = {'kind': 'monster', 'inherits': 'enemy.scout', 'speed': null};
      parent.remove('behavior');
      final child = EngineConfig.parse(jsonEncode(data)).prefabs['enemy.archer']!;
      expect(child.behavior, 'goblin');
      expect(child.speed, 4);
      parent['inherits'] = 'enemy.scout';
      expect(() => EngineConfig.parse(jsonEncode(data)), throwsFormatException);
      parent['inherits'] = 'unknown';
      expect(() => EngineConfig.parse(jsonEncode(data)), throwsFormatException);
    });

    test('Codex and one-time achievement grants survive removal and replay', () {
      final config = EngineConfig.parse(gameplay);
      EngineConfig.apply(config);
      expect(config.codex.single.titleAr, 'الممر');
      final sim = GameSimulation();
      final starting = sim.economy.manaCrystals;
      const claim = GameCommand(type: CommandType.claimAchievement, achievementId: 'studio.clue');
      sim.applyCommand(claim);
      expect(sim.claimedAchievementIds, isEmpty);
      sim.itemsCrafted = 1;
      sim.applyCommand(claim);
      expect(sim.economy.manaCrystals, starting + 20);
      EngineConfig.clear();
      final restored = GameSimulation();
      expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
      EngineConfig.apply(config);
      restored.applyCommand(claim);
      expect(restored.economy.manaCrystals, starting + 20);
    });

    test('Tower opt-in queues all authored waves and awards one floor', () {
      final data = jsonDecode(authored);
      data['waves']['e']['tower'] = true;
      data['waves']['e']['enabled'] = false;
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      final sim = GameSimulation(seed: 10)..enterTowerFloor();
      expect(sim.layout.seed, 47);
      expect(sim.enemies.last.kind, EnemyKind.archer);
      expect(sim.layout.totalWaves, 2);
      for (var i = 0; i < 5; i++) {
        sim.enemies.clear();
        sim.tick(0.05);
      }
      expect(sim.currentTowerFloor, 2);
      expect(sim.bestTowerFloor, 1);
      expect(sim.lastRunLoot, hasLength(1));
      expect(sim.economy.totalGatesCleared, 0);
    });

    test('a downloaded skill drives combat, cooldown, art, sound and fallback', () async {
      final sync = EngineSync(fetchText: (_) async => gameplay, persistJson: (_) async {});
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.current);
      final sim = GameSimulation(seed: 18)..enterGate(GateRank.e);
      sim.dismissStory();
      final originalSfx = GameSimulation.onSfx;
      addTearDown(() => GameSimulation.onSfx = originalSfx);
      final sounds = <String>[];
      GameSimulation.onSfx = sounds.add;
      const cast = GameCommand(type: CommandType.skill, skill: SkillId.storm);
      sim.applyCommand(cast);
      sim.applyCommand(cast);
      expect(sim.skillCooldowns[SkillId.storm], 2);
      expect(sim.projectiles, hasLength(6));
      final dagger = sim.projectiles.first;
      expect(dagger.damage, closeTo(sim.derived.skillPower * 1.65, 0.0001));
      expect(dagger.initialTtl, 0.5);
      expect(dagger.vfxSlot, 'vfx.hit_spark');
      expect(sim.playerActionState, 'cast');
      expect(sounds, ['crit']);
      EngineConfig.clear();
      expect(sim.cooldownDuration(SkillId.storm), SkillId.storm.cooldown);
    });

    test('healing uses the bound action cost and cooldown without exceeding max health', () {
      final data = jsonDecode(gameplay);
      data['skills']['ice']['pattern'] = 'heal';
      EngineConfig.apply(EngineConfig.parse(jsonEncode(data)));
      final sim = GameSimulation(seed: 14)..enterGate(GateRank.e);
      sim.dismissStory();
      sim.playerHp = sim.derived.maxHp - 1;
      final mp = sim.playerMp;
      const cast = GameCommand(type: CommandType.skill, skill: SkillId.storm);
      sim.applyCommand(cast);
      sim.applyCommand(cast);
      expect(sim.playerHp, sim.derived.maxHp);
      expect(sim.playerMp, mp - SkillId.storm.manaCost);
      expect(sim.projectiles, isEmpty);
      data['skillBindings'] = {'dash': 'ice'};
      expect(() => EngineConfig.parse(jsonEncode(data)), throwsFormatException);
    });

    test('class caps and prerequisites preserve purchased ranks across class changes', () {
      GameCatalog.apply(GameCatalog.parse(economy));
      final sim = GameSimulation()..level = 12..skillPoints = 3;
      const upgrade = GameCommand(type: CommandType.upgradeSkillNode, skillNode: SkillNode.arcaneSurge);
      sim.applyCommand(upgrade);
      expect(sim.skillPoints, 3);
      sim.applyCommand(const GameCommand(type: CommandType.upgradeSkillNode, skillNode: SkillNode.ironVitality));
      sim.applyCommand(upgrade);
      expect(sim.skillPoints, 1);
      sim.skillRanks[SkillNode.arcaneSurge] = 13;
      expect(sim.effectiveSkillRank(SkillNode.arcaneSurge), 10);
      sim.applyCommand(const GameCommand(type: CommandType.changeClass, hunterClass: HunterClass.battlemage));
      expect(sim.effectiveSkillRank(SkillNode.arcaneSurge), 13);
      sim.applyCommand(upgrade);
      GameCatalog.clear();
      final restored = GameSimulation();
      expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
      expect(restored.effectiveSkillRank(SkillNode.arcaneSurge), 10);
      expect(restored.skillRank(SkillNode.arcaneSurge), 14);
    });

    test('forge, shop, equip, respec and reload survive catalog rollback', () {
      GameCatalog.apply(GameCatalog.parse(economy));
      final sim = GameSimulation(seed: 31);
      final gold = sim.economy.gold;
      final keys = sim.economy.gateKeys;
      final crystals = sim.economy.manaCrystals;
      sim.applyCommand(const GameCommand(type: CommandType.buyKeyPack));
      expect(sim.economy.gateKeys, keys + 5);
      expect(sim.economy.manaCrystals, crystals - 12);
      sim.applyCommand(const GameCommand(
          type: CommandType.craftGuaranteedGear, targetRarity: ItemRarity.rare));
      final item = sim.inventory.first;
      expect(item.slot, EquipmentSlot.weapon);
      expect(sim.economy.gold, gold - 10);
      sim.applyCommand(GameCommand(type: CommandType.equipItem, itemId: item.id));
      sim.statPoints = 1;
      sim.applyCommand(const GameCommand(type: CommandType.allocateStat, statKey: 'str'));
      expect(sim.respecStats(), isTrue);
      GameCatalog.clear();
      final restored = GameSimulation(seed: 11);
      expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
      expect(restored.equipped[item.slot]?.id, item.id);
      expect(restored.equipped[item.slot]?.qualityPct, 115);
      expect(restored.keyPackCost, 40);
      expect(restored.economy.gold, gold - 10);
      expect(restored.statPoints, 1);
      expect(restored.itemsCrafted, 1);
    });

    for (final route in ['pass', 'stay']) {
      test('quest choice $route is exclusive, atomic and replay-safe across rollback', () {
        final config = EngineConfig.parse(gameplay);
        EngineConfig.apply(config);
        final sim = GameSimulation(seed: 15);
        final choice = GameCommand(type: CommandType.claimQuestReward, questId: 'studio.$route');
        final other = GameCommand(type: CommandType.claimQuestReward,
            questId: route == 'pass' ? 'studio.stay' : 'studio.pass');
        final gold = sim.economy.gold;
        final shards = sim.economy.shadowShards;
        sim.applyCommand(choice);
        expect(sim.claimedQuestIds, isEmpty);
        sim.itemsCrafted = 1;
        sim.economy.gold = 1000000000;
        sim.applyCommand(choice);
        expect(sim.claimedQuestIds, isEmpty);
        expect(sim.economy.shadowShards, shards);
        sim.economy.gold = gold;
        sim.applyCommand(choice);
        sim.applyCommand(other);
        sim.applyCommand(choice);
        expect(sim.economy.gold, gold + (route == 'pass' ? 8 : 10));
        expect(sim.economy.shadowShards, shards + (route == 'pass' ? 3 : 0));
        expect(sim.availableQuests.any((q) => q.id == 'studio.road'), route == 'pass');
        if (route == 'pass') {
          expect(sim.activeStoryBody, AppLocale.isAr ? 'اتبع الحجارة.' : 'Follow the stones.');
        }
        EngineConfig.clear();
        final older = GameSimulation();
        expect(older.importSaveJson(sim.exportSaveJson()), isTrue);
        expect(older.availableQuests.any((q) => q.id == 'studio.pass'), isFalse);
        EngineConfig.apply(config);
        final restored = GameSimulation();
        expect(restored.importSaveJson(older.exportSaveJson()), isTrue);
        restored.applyCommand(GameCommand.fromJson(choice.toJson()));
        restored.applyCommand(other);
        expect(restored.economy.gold, sim.economy.gold);
        expect(restored.activeStoryBody, isNull);
      });
    }

    test('a choice opens only its optional shortcut and survives relaunch', () {
      final data = jsonDecode(gameplay);
      data['quests'][0]['revealGate'] = 'city_main/city_main_gate_1';
      final config = EngineConfig.parse(jsonEncode(data));
      final patch = WorldMapPatch.parsePublished(
          File('test/fixtures/engine/portal_routes.json').readAsStringSync());
      config.checkWorld(patch.maps);
      EngineConfig.apply(config);
      for (final id in ['stay', 'pass']) {
        final sim = GameSimulation()..applyMapPatch(patch);
        sim.playerX = 2;
        sim.playerY = 6;
        expect(sim.nearbyTravelDoor, isNull);
        const travel = GameCommand(type: CommandType.travelDoor, doorId: 'city_main_gate_1');
        sim.applyCommand(travel);
        expect(sim.playerX, 2);
        sim.itemsCrafted = 1;
        sim.applyCommand(GameCommand(type: CommandType.claimQuestReward, questId: 'studio.$id'));
        final restored = GameSimulation()..applyMapPatch(patch);
        expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
        restored.playerX = 2;
        restored.playerY = 6;
        expect(restored.isGateVisible('city_main_gate_1'), id == 'pass');
        restored.applyCommand(travel);
        expect(restored.playerX, id == 'pass' ? 5 : 2);
      }
      data['quests'][0]['revealGate'] = 'city_main/missing';
      expect(() => EngineConfig.parse(jsonEncode(data)).checkWorld(patch.maps), throwsFormatException);
    });

    test('new NPC, zones and economy require build 16 and honor named spawns', () {
      final source = jsonDecode(File('test/fixtures/engine/world.json').readAsStringSync());
      final city = source['maps']['city_main'];
      city['rules'] = {'combat': true};
      city['solids'] = [
        for (final role in ['no_combat', 'spawn_zone', 'trigger'])
          {'type': 'circle', 'points': [[4, 4]], 'radius': 1, 'gameplay': true,
           'name': 'guide', 'role': role},
      ];
      final files = {
        DevBundleDocuments.worldPath: jsonEncode(source),
        DevBundleDocuments.manifestPath: '{"schemaVersion":1,"revision":1,"assets":{}}',
        DevBundleDocuments.enginePath: gameplay,
        DevBundleDocuments.catalogPath: economy,
      };
      final docs = DevBundleDocuments((path) => files[path]!, files.keys.toSet());
      expect(() => docs.checkMinimumBuild(15), throwsFormatException);
      docs.checkMinimumBuild(16);
      EngineConfig.apply(docs.engine!);
      final sim = GameSimulation()..applyMapPatch(docs.world);
      expect(sim.canUseCombatActions, isTrue);
      expect(sim.visibleNpcs, isEmpty);
      sim.playerX = sim.playerY = 4;
      sim.tick(0.05);
      expect(sim.visibleNpcs.single.point.y, 3.5);
      expect(sim.canUseCombatActions, isFalse);
      expect(sim.activeStoryBody, AppLocale.isAr ? 'فتش التلة.' : 'Search the ridge.');
      sim.dismissStory();
      sim.tick(0.05);
      expect(sim.activeStoryBody, isNull);
      for (final zone in city['solids']) {
        zone.remove('gameplay');
      }
      sim.applyMapPatch(WorldMapPatch.parsePublished(jsonEncode(source)));
      sim.playerX = sim.playerY = 4;
      expect(sim.canUseCombatActions, isTrue);
    });

    test('enabled Gate pins enemy variants, queues reinforcements and ends after the boss', () {
      EngineConfig.apply(EngineConfig.parse(authored));
      final sim = GameSimulation(seed: 7)..enterGate(GateRank.e);
      sim.dismissStory();
      expect(sim.layout.seed, 47);
      expect(sim.layout.totalWaves, 2);
      expect(sim.enemies, hasLength(2));
      expect(sim.enemies.first.tier, EnemyTier.elite);
      expect(sim.enemies.last.kind, EnemyKind.archer);
      expect(sim.enemies.last.radius, 0.55);
      expect(sim.enemies.last.assetSlot, 'enemy.archer');
      expect(sim.enemies.last.maxHp, 90 * GateRank.e.difficulty);
      sim.phase = GamePhase.defeat;
      sim.enterGate(GateRank.e);
      expect(sim.enemies, hasLength(2));
      EngineConfig.clear();
      sim.enemies.removeAt(0);
      sim.tick(0.05);
      expect(sim.enemies.last.kind, EnemyKind.archer);
      expect(sim.enemies, hasLength(2));
      void clearGroup() {
        sim.enemies.clear();
        sim.tick(0.05);
      }
      clearGroup();
      expect(sim.enemies.single.tier, EnemyTier.miniBoss);
      expect(sim.currentWave, 1);
      clearGroup();
      expect(sim.currentWave, 2);
      expect(sim.enemies.single.kind, EnemyKind.wolf);
      clearGroup();
      final boss = sim.enemies.single;
      expect(boss.kind, EnemyKind.boss);
      boss
        ..x = 0.1
        ..y = 0.1
        ..attackCooldown = 0
        ..hp = boss.maxHp * 0.3;
      sim.tick(0.05);
      expect(boss.telegraphMax, closeTo(0.54, 0.001));
      clearGroup();
      expect(sim.phase, GamePhase.victory);
      sim.dismissStory();
      sim.returnToHub();
      sim.enterGate(GateRank.e);
      expect(sim.layout.totalWaves, 4);
    });

    test('invalid active encounters fail before replacing the current configuration', () {
      for (final change in <void Function(dynamic)>[
        (gate) => gate['bossPhases'] = [0.4, 0.6],
        (gate) => gate['waves'][0]['maxAlive'] = 0,
        (gate) => gate['waves'][0]['enemies'][0]['id'] = 'gone',
        (gate) => gate['bossId'] = 'enemy.scout',
      ]) {
        final data = jsonDecode(authored);
        change(data['waves']['e']);
        expect(() => EngineConfig.parse(jsonEncode(data)), throwsFormatException);
        data['waves']['e']['enabled'] = false;
        expect(EngineConfig.parse(jsonEncode(data)).encounters, isEmpty);
      }
    });

    const validEngine = '''
{
  "schemaVersion": 1,
  "revision": 3,
  "prefabs": {
    "enemy.goblin": {"kind": "monster", "baseHp": 75, "baseDmg": 14, "speed": 2.8}
  },
  "skills": {
    "skill_slash": {"cooldown": 0.40, "range": 3.0, "damagePct": 135},
    "skill_storm": {"cooldown": 3.2, "range": 9.0, "damagePct": 85}
  },
  "waves": {
    "e": {
      "bossId": "enemy.boss",
      "bossPhases": [0.7, 0.35],
      "waves": [
        {"enemies": [{"id": "goblin", "count": 4}], "eliteCount": 1, "maxAlive": 8}
      ]
    }
  },
  "systemMessages": [
    {"id": "msg_1", "titleEn": "ALERT", "titleAr": "تنبيه", "bodyEn": "Boss near", "bodyAr": "زعيم قريب"}
  ]
}
''';

    test('parses, persists, and overrides skill cooldown live', () async {
      final sim = GameSimulation(seed: 1);
      final baseSlashCd = sim.cooldownDuration(SkillId.slash);

      final persisted = <String>[];
      final sync = EngineSync(
        persistJson: (raw) async => persisted.add(raw),
        fetchText: (_) async => validEngine,
      );
      await sync.refresh();

      expect(sync.status, EngineSyncStatus.current);
      expect(persisted.length, 1);
      expect(sim.cooldownDuration(SkillId.slash), closeTo(0.40, 1e-6));
      expect(sim.cooldownDuration(SkillId.slash), isNot(baseSlashCd));
      expect(EngineConfig.active?.waves[GateRank.e]?.first.eliteCount, 1);
      expect(EngineConfig.active?.systemMessages.first.titleAr, 'تنبيه');
    });

    test('rejects revision downgrade on refresh', () async {
      final sync = EngineSync(
        cachedJson: validEngine,
        persistJson: (_) async {},
        fetchText: (_) async => '{"schemaVersion": 1, "revision": 2}',
      );
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(sync.config?.revision, 3);
    });

    test('partial skill updates survive failed writes, retry and restart', () async {
      const partial = '''
      {"schemaVersion":1,"revision":4,"skills":{
        "skill_slash":{"cooldown":0.35},"skill_dash":{"cooldown":1.2},
        "skill_storm":{"cooldown":2.4},"skill_domain":{"cooldown":7.5}
      }}
      ''';
      var canSave = false;
      String? saved;
      final sync = EngineSync(
        cachedJson: validEngine,
        persistJson: (raw) async {
          if (!canSave) throw Exception('Storage unavailable');
          saved = raw;
        },
        fetchText: (_) async => partial,
      );
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(sync.config?.revision, 3);
      expect(EngineConfig.active?.revision, 3);
      canSave = true;
      await sync.refresh();
      expect(saved, partial);
      EngineConfig.clear();
      final reopened = EngineSync(
        cachedJson: saved,
        persistJson: (_) async => fail('Already cached'),
        fetchText: (_) async => '{"schemaVersion":1,"revision":4}',
      );
      await reopened.refresh();
      final sim = GameSimulation(seed: 1);
      expect(SkillId.values.map(sim.cooldownDuration), [0.35, 1.2, 2.4, 7.5]);
    });

    test('malformed cached and remote values keep the last good config', () async {
      const bad = '{"schemaVersion":1,"revision":5,"skills":{"a":{"sfxClip":3}}}';
      final sync = EngineSync(
        cachedJson: bad,
        persistJson: (_) async {},
        fetchText: (_) async => bad,
      );
      expect(sync.config, isNull);
      await sync.refresh();
      expect(sync.status, EngineSyncStatus.failed);
      expect(EngineConfig.active, isNull);
      final cached = EngineSync(
        cachedJson: validEngine,
        persistJson: (_) async => fail('Invalid data must stay out of storage'),
        fetchText: (_) async => bad,
      );
      await cached.refresh();
      expect(cached.status, EngineSyncStatus.failed);
      expect(EngineConfig.active?.revision, 3);
    });
  });
}
