import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/economy.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('R-01 SaveStore persistence (simulated restart)', () {
    test(
      'saves, clears in-memory cache, re-initializes and restores exact JSON',
      () async {
        SharedPreferences.setMockInitialValues({});
        SaveStore.resetForTesting();
        // Keep the test hermetic: never read or mark a developer's root files.
        SaveStore.configureForTesting(legacyLoader: () => null);

        await SaveStore.init();
        expect(SaveStore.isInitialized, isTrue);
        expect(SaveStore.lastError, isNull);

        final sim = GameSimulation(seed: 100);
        sim.level = 12;
        sim.economy.silver = 777;
        sim.sfxEnabled = false;
        sim.autoBattleEnabled = true;
        final savedJson = sim.exportSaveJson();

        final savedOk = await SaveStore.save(savedJson);
        expect(savedOk, isTrue);
        expect(SaveStore.lastError, isNull);

        // Simulate full app restart by clearing cached singleton fields
        SaveStore.resetForTesting();
        SaveStore.configureForTesting(legacyLoader: () => null);
        await SaveStore.init();
        final reloaded = SaveStore.load();
        expect(reloaded, isNotNull);

        final restored = GameSimulation(seed: 999);
        expect(restored.importSaveJson(reloaded!), isTrue);
        expect(restored.level, 12);
        expect(restored.economy.silver, 777);
        expect(restored.sfxEnabled, isFalse);
        expect(restored.autoBattleEnabled, isTrue);
      },
    );
  });

  group('R-03 Loot rarity probability math', () {
    test('base odds match published table and always sum to 1.0 for every rank', () {
      for (final rank in GateRank.values) {
        final base = EconomyState.dungeonDropOdds(rank);
        final adj0 = GameSimulation.computeAdjustedDropOdds(rank, 0.0);
        final sum0 = adj0.values.fold(0.0, (a, b) => a + b);
        expect(
          sum0,
          closeTo(1.0, 1e-9),
          reason: 'Sum failed at dropBonus=0 for $rank',
        );

        for (final rarity in ItemRarity.values) {
          expect(adj0[rarity], closeTo(base[rarity] ?? 0.0, 1e-9));
        }

        // Verify medium and max practical dropBonus remain normalized and valid
        for (final bonus in [0.25, 0.50, 0.90]) {
          final adj = GameSimulation.computeAdjustedDropOdds(rank, bonus);
          final sum = adj.values.fold(0.0, (a, b) => a + b);
          expect(
            sum,
            closeTo(1.0, 1e-9),
            reason: 'Sum failed at dropBonus=$bonus for $rank',
          );

          // Zero base probabilities must stay zero (e.g. common in RED gate)
          if ((base[ItemRarity.common] ?? 0.0) == 0.0) {
            expect(adj[ItemRarity.common], 0.0);
          }

          // Direction of quality improvement: higher bonus increases mythic odds
          expect(
            adj[ItemRarity.mythic]!,
            greaterThanOrEqualTo(adj0[ItemRarity.mythic]!),
          );
          expect(
            adj[ItemRarity.legendary]!,
            greaterThanOrEqualTo(adj0[ItemRarity.legendary]!),
          );
        }
      }
    });

    test('high PER + Fortune Eye 3/3 improves odds without guaranteeing Mythic in E-Rank', () {
      final sim = GameSimulation(seed: 42);
      // Max practical PER + Fortune Eye rank 3
      sim.baseStats = sim.baseStats.copyWith(per: 60);
      sim.skillRanks[SkillNode.fortuneEye] = 3;
      sim.applyCommand(
        const GameCommand(
          type: CommandType.changeClass,
          hunterClass: HunterClass.monarch,
        ),
      );

      final baseE = GameSimulation.computeAdjustedDropOdds(GateRank.e, 0.0);
      final boostedE = GameSimulation.computeAdjustedDropOdds(
        GateRank.e,
        sim.derived.dropBonus,
      );

      expect(
        boostedE[ItemRarity.mythic]!,
        greaterThan(baseE[ItemRarity.mythic]!),
      );
      // Must stay dramatically below the old broken ~16% bug
      expect(boostedE[ItemRarity.mythic]!, lessThan(0.005));
      expect(boostedE[ItemRarity.legendary]!, lessThan(0.02));
    });

    test('seeded rarity rolls at max luck follow adjusted E-Rank odds without guaranteed Mythic', () {
      final sim = GameSimulation(seed: 12345);
      sim.baseStats = sim.baseStats.copyWith(per: 60);
      sim.skillRanks[SkillNode.fortuneEye] = 3;
      sim.applyCommand(
        const GameCommand(
          type: CommandType.changeClass,
          hunterClass: HunterClass.monarch,
        ),
      );

      const sampleSize = 20000;
      final counts = <ItemRarity, int>{
        for (final rarity in ItemRarity.values) rarity: 0,
      };
      for (var i = 0; i < sampleSize; i++) {
        final rarity = sim.debugRollRarity(GateRank.e);
        counts[rarity] = counts[rarity]! + 1;
      }

      // Published adjusted E-Rank max-luck table (Common .. Mythic).
      const expected = <ItemRarity, double>{
        ItemRarity.common: 0.472316,
        ItemRarity.uncommon: 0.315593,
        ItemRarity.rare: 0.158698,
        ItemRarity.epic: 0.042723,
        ItemRarity.legendary: 0.009429,
        ItemRarity.mythic: 0.001241,
      };
      expect(counts.values.fold<int>(0, (a, b) => a + b), sampleSize);
      expect(
        counts[ItemRarity.common]! / sampleSize,
        closeTo(expected[ItemRarity.common]!, 0.025),
      );
      expect(
        counts[ItemRarity.uncommon]! / sampleSize,
        closeTo(expected[ItemRarity.uncommon]!, 0.025),
      );
      expect(
        counts[ItemRarity.rare]! / sampleSize,
        closeTo(expected[ItemRarity.rare]!, 0.02),
      );
      expect(
        counts[ItemRarity.epic]! / sampleSize,
        closeTo(expected[ItemRarity.epic]!, 0.01),
      );
      expect(
        counts[ItemRarity.legendary]! / sampleSize,
        closeTo(expected[ItemRarity.legendary]!, 0.004),
      );
      // Mythic is rare but possible, never guaranteed and far below the old ~16% bug.
      expect(counts[ItemRarity.mythic]!, inInclusiveRange(1, 60));
    });
  });

  group('Milestone 1 verified data integrity fixes', () {
    test('debugForceEpicDrop does NOT increment itemsCrafted', () {
      final sim = GameSimulation(seed: 7);
      expect(sim.itemsCrafted, 0);
      sim.debugForceEpicDrop();
      expect(sim.inventory, isNotEmpty);
      expect(sim.itemsCrafted, 0);
    });

    test(
      'dailyStreak preserves on consecutive day and resets after skipped day',
      () {
        final sim = GameSimulation(seed: 9);
        final now = DateTime.now();
        final day1 = DateTime(now.year, now.month, now.day);
        sim.ensureDailyReset(now: day1);
        sim.dailyKills = 10;
        sim.dailyGathers = 3;
        sim.dailyGates = 1;
        sim.applyCommand(const GameCommand(type: CommandType.claimDailyTrial));
        expect(sim.dailyStreak, 1);

        // Same day: streak stays 1
        sim.ensureDailyReset(
          now: DateTime(day1.year, day1.month, day1.day, 23, 59),
        );
        expect(sim.dailyStreak, 1);

        // Next calendar day (+1 day): streak preserved, daily counters reset
        final day2 = DateTime(day1.year, day1.month, day1.day + 1);
        sim.ensureDailyReset(
          now: DateTime(day2.year, day2.month, day2.day, 0, 5),
        );
        expect(sim.dailyStreak, 1);
        expect(sim.dailyKills, 0);
        expect(sim.dailyTrialClaimed, isFalse);

        // Skipped a full day (day2 -> day4 = +2 days): streak resets to 0
        final day4 = DateTime(day2.year, day2.month, day2.day + 2);
        sim.ensureDailyReset(
          now: DateTime(day4.year, day4.month, day4.day, 8, 0),
        );
        expect(sim.dailyStreak, 0);
      },
    );

    test('_serial persists across save/load and avoids duplicate IDs on legacy v1 saves', () {
      final sim = GameSimulation(seed: 11);
      sim.applyCommand(const GameCommand(type: CommandType.summonRelic));
      sim.applyCommand(const GameCommand(type: CommandType.summonRelic));
      final beforeSerial = sim.nextSerial;
      final json = sim.exportSaveJson();

      final restored = GameSimulation(seed: 22);
      expect(restored.importSaveJson(json), isTrue);
      expect(restored.nextSerial, greaterThanOrEqualTo(beforeSerial));

      // Legacy v1 save without 'serial' field still derives safe _serial from item IDs
      const legacyJson = '''
      {
        "version": 1,
        "level": 3,
        "inventory": [
          {
            "id": "item_42_1234",
            "name": "Rare Shadow Edge",
            "slot": "weapon",
            "rarity": "rare",
            "level": 3,
            "str": 5, "agi": 2, "vit": 1, "intl": 1, "per": 1,
            "weaponDamage": 15.0,
            "armorDefense": 0.0,
            "enhanceLevel": 0,
            "isCosmeticSpecial": false
          }
        ]
      }
      ''';
      final fromLegacy = GameSimulation(seed: 33);
      expect(fromLegacy.importSaveJson(legacyJson), isTrue);
      expect(fromLegacy.nextSerial, greaterThan(42));
      // Backward compatibility defaults for newly persisted settings
      expect(fromLegacy.sfxEnabled, isTrue);
      expect(fromLegacy.autoBattleEnabled, isFalse);
    });
  });
}
