import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/economy.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/item.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/systems/dungeon_generator.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  group('P-A campaign progression & gating', () {
    test('fresh Lv.0 hunter can only enter E-Rank gate', () {
      final sim = GameSimulation(seed: 1);
      expect(sim.isGateUnlocked(GateRank.e), isTrue);
      for (final r in GateRank.values.skip(1)) {
        expect(sim.isGateUnlocked(r), isFalse, reason: '${r.name} should start locked');
        final keysBefore = sim.economy.gateKeys;
        sim.enterGate(r);
        expect(sim.phase, GamePhase.hub);
        expect(sim.economy.gateKeys, keysBefore);
      }
    });

    test('strict AND gates require both level and previous clears (plus class/sub/tower)', () {
      final sim = GameSimulation(seed: 2);
      // Level alone does not unlock D
      sim.level = 10;
      expect(sim.isGateUnlocked(GateRank.d), isFalse);
      // Clears alone do not unlock D
      sim.level = 5;
      sim.economy.gateClears[GateRank.e.name] = 10;
      expect(sim.isGateUnlocked(GateRank.d), isFalse);
      // Both unlock D
      sim.level = 10;
      expect(sim.isGateUnlocked(GateRank.d), isTrue);

      // C requires Lv.22, D x15 AND evolved Class
      sim.level = 22;
      sim.economy.gateClears[GateRank.d.name] = 15;
      expect(sim.isGateUnlocked(GateRank.c), isFalse);
      sim.hunterClass = HunterClass.assassin;
      expect(sim.isGateUnlocked(GateRank.c), isTrue);

      // RED requires Lv.85, S x25 AND Tower F30
      sim.level = 85;
      sim.economy.gateClears[GateRank.s.name] = 25;
      expect(sim.isGateUnlocked(GateRank.red), isFalse);
      sim.bestTowerFloor = 30;
      expect(sim.isGateUnlocked(GateRank.red), isTrue);
    });

    test('Class and Sub-Evolution enforce Lv.10 and Lv.40 thresholds', () {
      final sim = GameSimulation(seed: 3);
      sim.applyCommand(
        const GameCommand(type: CommandType.changeClass, hunterClass: HunterClass.assassin),
      );
      expect(sim.hunterClass, HunterClass.novice);

      sim.level = 10;
      sim.applyCommand(
        const GameCommand(type: CommandType.changeClass, hunterClass: HunterClass.assassin),
      );
      expect(sim.hunterClass, HunterClass.assassin);

      sim.applyCommand(
        const GameCommand(
          type: CommandType.changeSubEvolution,
          subEvolution: SubEvolution.nightblade,
        ),
      );
      expect(sim.subEvolution, SubEvolution.none);

      sim.level = 40;
      sim.applyCommand(
        const GameCommand(
          type: CommandType.changeSubEvolution,
          subEvolution: SubEvolution.nightblade,
        ),
      );
      expect(sim.subEvolution, SubEvolution.nightblade);
    });

    test('dungeon wave counts scale 4..7 across Gate ranks', () {
      expect(DungeonGenerator.generate(GateRank.e, seed: 1).totalWaves, 4);
      expect(DungeonGenerator.generate(GateRank.d, seed: 1).totalWaves, 4);
      expect(DungeonGenerator.generate(GateRank.c, seed: 1).totalWaves, 5);
      expect(DungeonGenerator.generate(GateRank.b, seed: 1).totalWaves, 5);
      expect(DungeonGenerator.generate(GateRank.a, seed: 1).totalWaves, 6);
      expect(DungeonGenerator.generate(GateRank.s, seed: 1).totalWaves, 6);
      expect(DungeonGenerator.generate(GateRank.red, seed: 1).totalWaves, 7);
    });

    test('gateClears persists and legacy saves credit totalGatesCleared to E-Rank', () {
      final sim = GameSimulation(seed: 4);
      sim.economy.gateClears[GateRank.e.name] = 12;
      sim.economy.gateClears[GateRank.d.name] = 3;
      final json = sim.exportSaveJson();

      final loaded = GameSimulation(seed: 5);
      expect(loaded.importSaveJson(json), isTrue);
      expect(loaded.economy.gateClears[GateRank.e.name], 12);
      expect(loaded.economy.gateClears[GateRank.d.name], 3);

      // Legacy v1 payload without gateClears key
      final legacyMap = jsonDecode(json) as Map<String, dynamic>;
      final legacyEco = legacyMap['economy'] as Map<String, dynamic>;
      legacyEco.remove('gateClears');
      legacyEco['totalGatesCleared'] = 7;
      final legacyLoaded = GameSimulation(seed: 6);
      expect(legacyLoaded.importSaveJson(jsonEncode(legacyMap)), isTrue);
      expect(legacyLoaded.economy.gateClears[GateRank.e.name], 7);
    });
  });

  group('P-B loot quality, +30 enhance & pity', () {
    test('enhance curve scales exponentially, caps at +30 and gives milestone bonuses', () {
      expect(GearItem.enhanceMultiplier(0), closeTo(1.0, 1e-9));
      expect(GearItem.enhanceMultiplier(10), closeTo(1.0 + 0.45 + 0.10, 1e-9));
      expect(GearItem.enhanceMultiplier(20), closeTo(1.0 + 0.90 + 0.20, 1e-9));
      expect(GearItem.enhanceMultiplier(30), closeTo(1.0 + 1.35 + 0.30, 1e-9));
      expect(GearItem.enhanceGoldCost(20), greaterThan(GearItem.enhanceGoldCost(5)));
      expect(GearItem.enhanceBaseChance(0), 1.0);
      expect(GearItem.enhanceBaseChance(25), 0.15);
    });

    test('qualityPct rolls inside 80..120 and persists in JSON (legacy defaults to 100)', () {
      final sim = GameSimulation(seed: 9);
      sim.debugForceEpicDrop();
      final item = sim.inventory.first;
      expect(item.qualityPct, inInclusiveRange(80, 120));

      final roundtrip = GearItem.fromJson(item.toJson());
      expect(roundtrip.qualityPct, item.qualityPct);

      final legacyJson = item.toJson()..remove('qualityPct');
      expect(GearItem.fromJson(legacyJson).qualityPct, 100);
    });

    test('per-rank drop pity guarantees minimum rarity at threshold', () {
      final sim = GameSimulation(seed: 12);
      sim.economy.rankDropPity[GateRank.e.name] =
          EconomyState.pityThresholdFor(GateRank.e) - 1;
      final rolled = sim.debugRollRarity(GateRank.e);
      expect(
        rolled.index,
        greaterThanOrEqualTo(EconomyState.pityMinRarityFor(GateRank.e).index),
      );
      expect(sim.economy.rankDropPity[GateRank.e.name], 0);
    });

    test('forge craft costs are rebalanced upward for long progression', () {
      expect(GameSimulation.craftShardCost(ItemRarity.epic), 85);
      expect(GameSimulation.craftShardCost(ItemRarity.legendary), 280);
      expect(GameSimulation.craftShardCost(ItemRarity.mythic), 800);
      expect(GameSimulation.craftGoldCost(ItemRarity.mythic), 35000);
    });

    test('rankDropPity and enhancePity persist across save/load', () {
      final sim = GameSimulation(seed: 15);
      sim.economy.rankDropPity[GateRank.c.name] = 9;
      sim.economy.enhancePity[EquipmentSlot.weapon.name] = 4;
      final json = sim.exportSaveJson();

      final loaded = GameSimulation(seed: 16);
      expect(loaded.importSaveJson(json), isTrue);
      expect(loaded.economy.rankDropPity[GateRank.c.name], 9);
      expect(loaded.economy.enhancePity[EquipmentSlot.weapon.name], 4);
    });
  });

  group('M-1 enemy tiers, types & level scaling', () {
    test('EnemyKind exposes combat archetype EnemyType', () {
      expect(EnemyKind.goblin.type, EnemyType.swarm);
      expect(EnemyKind.archer.type, EnemyType.ranged);
      expect(EnemyKind.brute.type, EnemyType.tank);
      expect(EnemyKind.boss.type, EnemyType.bruiserBoss);
    });

    test('wave spawns assign chapter level and promote elite / sovereign tiers', () {
      final sim = GameSimulation(seed: 21);
      sim.enterGate(GateRank.e);
      sim.dismissStory();
      expect(sim.enemies, isNotEmpty);
      expect(sim.enemies.every((e) => e.level == GateRank.e.recommendedLevel), isTrue);
      expect(sim.enemies.every((e) => e.tier == EnemyTier.normal), isTrue);

      // Unlock RED and enter -> wave 1 starts at Lv.85
      sim.level = 90;
      sim.hunterClass = HunterClass.monarch;
      sim.subEvolution = SubEvolution.legionCommander;
      sim.bestTowerFloor = 30;
      sim.economy.gateKeys = 10;
      for (final r in GateRank.values) {
        sim.economy.gateClears[r.name] = 35;
      }
      sim.enterGate(GateRank.red);
      expect(sim.enemies.every((e) => e.level == GateRank.red.recommendedLevel), isTrue);
      // Verify biome spawn pools populate new signature monsters.
      expect(
        sim.enemies.any((e) =>
            e.kind == EnemyKind.wraith ||
            e.kind == EnemyKind.golem ||
            e.kind == EnemyKind.frostElf ||
            e.kind == EnemyKind.serpent),
        isTrue,
      );
    });

    test('M-2 signature biome monsters map to combat archetypes', () {
      expect(EnemyKind.spider.type, EnemyType.swarm);
      expect(EnemyKind.serpent.type, EnemyType.assassin);
      expect(EnemyKind.wisp.type, EnemyType.caster);
      expect(EnemyKind.wolf.type, EnemyType.assassin);
      expect(EnemyKind.golem.type, EnemyType.tank);
      expect(EnemyKind.wraith.type, EnemyType.caster);
    });
  });

  group('P-C/P-D/R-11 skills, shadow leveling, mastery & SFX hook', () {
    test('skill tree expands to rank 10 with balanced scaling', () {
      final sim = GameSimulation(seed: 31);
      sim.skillPoints = 12;
      for (var i = 0; i < 12; i++) {
        sim.applyCommand(
          const GameCommand(
            type: CommandType.upgradeSkillNode,
            skillNode: SkillNode.bladeMastery,
          ),
        );
      }
      expect(sim.skillRank(SkillNode.bladeMastery), GameSimulation.maxSkillRank);
      expect(sim.skillPoints, 2);
    });

    test('shadow evolution costs scale up and shadows level up with XP', () {
      expect(ShadowTier.knight.shardCost, 35);
      expect(ShadowTier.eliteKnight.shardCost, 120);
      expect(ShadowTier.commander.shardCost, 350);
      expect(ShadowTier.commander.abyssHeartCost, 5);

      final s = ShadowUnit(
        id: 'sh_1',
        name: 'Goblin',
        sourceKind: EnemyKind.goblin,
        rank: GateRank.e,
        damage: 10,
        maxHp: 50,
        x: 0,
        y: 0,
      );
      final baseDmg = s.damage;
      expect(s.gainXp(100), isTrue);
      expect(s.shadowLevel, 2);
      expect(s.damage, greaterThan(baseDmg));
    });

    test('mastery rank, bestiary kills and shadow level persist across save/load', () {
      final sim = GameSimulation(seed: 32);
      sim.masteryRank = 5;
      sim.masteryXp = 40;
      sim.bestiaryKills[EnemyKind.goblin.name] = 60;
      expect(sim.bestiaryBonusFor(EnemyKind.goblin), closeTo(0.006, 1e-9));
      sim.shadows.add(
        ShadowUnit(
          id: 'sh_2',
          name: 'Wolf',
          sourceKind: EnemyKind.wolf,
          rank: GateRank.b,
          damage: 20,
          maxHp: 100,
          x: 0,
          y: 0,
          shadowLevel: 7,
          shadowXp: 15,
        ),
      );
      final json = sim.exportSaveJson();

      final loaded = GameSimulation(seed: 33);
      expect(loaded.importSaveJson(json), isTrue);
      expect(loaded.masteryRank, 5);
      expect(loaded.masteryXp, 40);
      expect(loaded.bestiaryKills[EnemyKind.goblin.name], 60);
      expect(loaded.shadows.single.shadowLevel, 7);
      expect(loaded.shadows.single.shadowXp, 15);
    });

    test('GameSimulation.onSfx emits slash/dash clips cleanly', () {
      final played = <String>[];
      GameSimulation.onSfx = played.add;
      addTearDown(() => GameSimulation.onSfx = null);

      final sim = GameSimulation(seed: 34);
      sim.enterGate(GateRank.e);
      sim.dismissStory();
      sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.slash));
      sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.dash));
      expect(played, containsAll(['slash', 'dash']));
    });
  });
}
