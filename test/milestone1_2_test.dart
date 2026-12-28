import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/economy.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/item.dart';
import 'package:shadow_gates/core/models/quest.dart';
import 'package:shadow_gates/core/models/stats.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/save_store.dart';
import 'package:shadow_gates/engine/save_store_stub.dart'
    if (dart.library.io) 'package:shadow_gates/engine/save_store_io.dart'
    as legacy_io;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  String saveJson({int level = 1, int silver = 0}) => jsonEncode({
    'version': 1,
    'level': level,
    'economy': {'silver': silver},
  });

  group('SaveStore serialized lifecycle', () {
    setUp(SaveStore.resetForTesting);
    tearDown(SaveStore.resetForTesting);

    test(
      'multiple consecutive saves persist newest payload in order',
      () async {
        final backing = <String, String>{};
        final writes = <String>[];
        SaveStore.configureForTesting(
          reader: (key) async => backing[key],
          writer: (key, value) async {
            writes.add(value);
            backing[key] = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final payloads = [
          for (var level = 1; level <= 6; level++)
            saveJson(level: level, silver: level * 10),
        ];
        for (final payload in payloads) {
          expect(await SaveStore.save(payload), isTrue);
        }

        expect(writes, payloads);
        expect(SaveStore.load(), payloads.last);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.saveStatus, SaveStatus.idle);
        expect(SaveStore.lastError, isNull);
      },
    );

    test(
      'overlapping saves are serialized and older payloads cannot win',
      () async {
        final backing = <String, String>{};
        final payloads = <String>[];
        final completions = <Completer<bool>>[];
        SaveStore.configureForTesting(
          reader: (key) async => backing[key],
          writer: (key, value) {
            payloads.add(value);
            final completer = Completer<bool>();
            completions.add(completer);
            return completer.future.then((ok) {
              if (ok) backing[key] = value;
              return ok;
            });
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final a = saveJson(level: 1, silver: 11);
        final b = saveJson(level: 2, silver: 22);
        final c = saveJson(level: 3, silver: 33);

        final fa = SaveStore.save(a);
        await Future<void>.delayed(Duration.zero);
        expect(payloads, [a]);

        final fb = SaveStore.save(b);
        final fc = SaveStore.save(c);
        expect(payloads, [a], reason: 'writes must not overlap');

        completions[0].complete(true);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(payloads, [
          a,
          c,
        ], reason: 'latest payload supersedes pending stale B');

        completions[1].complete(true);
        expect(await fa, isTrue);
        expect(await fb, isTrue);
        expect(await fc, isTrue);
        expect(backing[SaveStore.saveKey], c);
        expect(SaveStore.load(), c);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.saveStatus, SaveStatus.idle);
      },
    );

    test(
      'failed save retries with bounded policy then succeeds on retry',
      () async {
        var attempts = 0;
        String? persisted;
        SaveStore.configureForTesting(
          reader: (key) async => persisted,
          writer: (key, value) async {
            attempts++;
            if (attempts < 3) return false;
            persisted = value;
            return true;
          },
          retryDelays: const [Duration.zero, Duration.zero, Duration.zero],
        );
        await SaveStore.init();

        final json = saveJson(level: 5, silver: 500);
        expect(await SaveStore.save(json), isTrue);
        expect(attempts, 3);
        expect(persisted, json);
        expect(SaveStore.load(), json);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.saveStatus, SaveStatus.idle);
        expect(SaveStore.lastError, isNull);
      },
    );

    test(
      'retries stop at bounded limit and preserve dirty state for manual retry',
      () async {
        var attempts = 0;
        var shouldFail = false;
        String? persisted;
        SaveStore.configureForTesting(
          reader: (key) async => persisted,
          writer: (key, value) async {
            attempts++;
            if (shouldFail) return false;
            persisted = value;
            return true;
          },
          retryDelays: const [Duration.zero, Duration.zero],
        );
        await SaveStore.init();
        final old = saveJson(level: 1, silver: 1);
        expect(await SaveStore.save(old), isTrue);
        expect(attempts, 1);

        shouldFail = true;
        final newer = saveJson(level: 8, silver: 800);
        expect(await SaveStore.save(newer), isFalse);
        expect(
          attempts,
          4,
          reason: '1 initial + 2 retries after 1 earlier successful save',
        );
        expect(SaveStore.saveStatus, SaveStatus.failed);
        expect(SaveStore.hasPendingSave, isTrue);
        expect(SaveStore.lastError, contains('returned false'));
        expect(
          SaveStore.load(),
          old,
          reason: 'failed write must not masquerade as persisted',
        );

        shouldFail = false;
        attempts = 0;
        expect(await SaveStore.retryPending(), isTrue);
        expect(attempts, 1);
        expect(SaveStore.load(), newer);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.lastError, isNull);
        expect(SaveStore.saveStatus, SaveStatus.idle);
      },
    );

    test('writer exceptions are caught, tracked, and recoverable', () async {
      var shouldThrow = true;
      String? persisted;
      SaveStore.configureForTesting(
        reader: (key) async => persisted,
        writer: (key, value) async {
          if (shouldThrow) throw StateError('simulated disk offline');
          persisted = value;
          return true;
        },
        retryDelays: const [],
      );
      await SaveStore.init();

      final json = saveJson(level: 6, silver: 600);
      expect(await SaveStore.save(json), isFalse);
      expect(SaveStore.lastError, contains('simulated disk offline'));
      expect(SaveStore.hasPendingSave, isTrue);
      expect(SaveStore.saveStatus, SaveStatus.failed);

      shouldThrow = false;
      expect(await SaveStore.retryPending(), isTrue);
      expect(SaveStore.load(), json);
      expect(SaveStore.lastError, isNull);
      expect(SaveStore.saveStatus, SaveStatus.idle);
    });

    test(
      'older successful completion does not clear newer failed write state',
      () async {
        final backing = <String, String>{};
        final payloads = <String>[];
        final completions = <Completer<bool>>[];
        SaveStore.configureForTesting(
          reader: (key) async => backing[key],
          writer: (key, value) {
            payloads.add(value);
            final completer = Completer<bool>();
            completions.add(completer);
            return completer.future.then((ok) {
              if (ok) backing[key] = value;
              return ok;
            });
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final older = saveJson(level: 1, silver: 10);
        final newer = saveJson(level: 2, silver: 20);
        final fOlder = SaveStore.save(older);
        await Future<void>.delayed(Duration.zero);
        final fNewer = SaveStore.save(newer);

        completions[0].complete(true);
        await Future<void>.delayed(Duration.zero);
        await Future<void>.delayed(Duration.zero);
        expect(payloads, [older, newer]);

        completions[1].complete(false);
        expect(await fOlder, isTrue);
        expect(await fNewer, isFalse);
        expect(SaveStore.lastError, isNotNull);
        expect(SaveStore.hasPendingSave, isTrue);
        expect(SaveStore.saveStatus, SaveStatus.failed);
        expect(SaveStore.load(), older);
        expect(backing[SaveStore.saveKey], older);
      },
    );
  });

  group('Legacy desktop migration', () {
    setUp(SaveStore.resetForTesting);
    tearDown(SaveStore.resetForTesting);

    test('valid legacy save migrates, persists, and marks original without deleting', () async {
      final backing = <String, String>{};
      final legacy = saveJson(level: 7, silver: 700);
      var markerCalls = 0;
      SaveStore.configureForTesting(
        reader: (key) async => backing[key],
        writer: (key, value) async {
          backing[key] = value;
          return true;
        },
        legacyLoader: () => legacy,
        legacyMarker: () {
          markerCalls++;
          return true;
        },
        retryDelays: const [],
      );

      await SaveStore.init();
      expect(SaveStore.legacyMigrationResult, LegacyMigrationResult.success);
      expect(SaveStore.lastError, isNull);
      expect(backing[SaveStore.saveKey], legacy);
      expect(markerCalls, 1);
      expect(SaveStore.load(), legacy);
      expect(SaveStore.isInitialized, isTrue);
    });

    test(
      'legacy migration write failure keeps error and does not mark migrated',
      () async {
        final backing = <String, String>{};
        final legacy = saveJson(level: 7, silver: 700);
        var writerCalls = 0;
        var markerCalls = 0;
        SaveStore.configureForTesting(
          reader: (key) async => backing[key],
          writer: (key, value) async {
            writerCalls++;
            return false;
          },
          legacyLoader: () => legacy,
          legacyMarker: () {
            markerCalls++;
            return true;
          },
          retryDelays: const [],
        );

        await SaveStore.init();
        expect(
          SaveStore.legacyMigrationResult,
          LegacyMigrationResult.persistFailed,
        );
        expect(writerCalls, 1);
        expect(markerCalls, 0);
        expect(SaveStore.lastError, isNotNull);
        expect(SaveStore.lastError, contains('migrate legacy'));
        expect(backing[SaveStore.saveKey], isNull);
        expect(
          SaveStore.load(),
          legacy,
          reason: 'original legacy data remains readable',
        );
      },
    );

    test(
      'marker failure is explicit and can be retried without rewriting data',
      () async {
        final backing = <String, String>{};
        final legacy = saveJson(level: 9, silver: 900);
        var markerShouldSucceed = false;
        var markerCalls = 0;
        var writerCalls = 0;
        SaveStore.configureForTesting(
          reader: (key) async => backing[key],
          writer: (key, value) async {
            writerCalls++;
            backing[key] = value;
            return true;
          },
          legacyLoader: () => legacy,
          legacyMarker: () {
            markerCalls++;
            return markerShouldSucceed;
          },
          retryDelays: const [],
        );

        await SaveStore.init();
        expect(
          SaveStore.legacyMigrationResult,
          LegacyMigrationResult.markerFailed,
        );
        expect(SaveStore.lastError, contains('marker could not be written'));
        expect(SaveStore.isInitialized, isTrue);
        expect(SaveStore.load(), legacy);
        expect(writerCalls, 1);
        expect(markerCalls, 1);

        markerShouldSucceed = true;
        expect(await SaveStore.retryPending(), isTrue);
        expect(SaveStore.legacyMigrationResult, LegacyMigrationResult.success);
        expect(SaveStore.lastError, isNull);
        expect(writerCalls, 1, reason: 'data was already persisted');
        expect(markerCalls, 2);
      },
    );

    test('invalid legacy save is rejected before any write', () async {
      var writerCalls = 0;
      var markerCalls = 0;
      SaveStore.configureForTesting(
        reader: (key) async => null,
        writer: (key, value) async {
          writerCalls++;
          return true;
        },
        legacyLoader: () => '{"version":1,"level":"not-an-int"}',
        legacyMarker: () {
          markerCalls++;
          return true;
        },
        retryDelays: const [],
      );

      await SaveStore.init();
      expect(
        SaveStore.legacyMigrationResult,
        LegacyMigrationResult.invalidJson,
      );
      expect(writerCalls, 0);
      expect(markerCalls, 0);
      expect(SaveStore.lastError, isNotNull);
      expect(SaveStore.load(), isNull);
    });
  });

  group('Legacy desktop IO path', () {
    test('marker preserves original file and prevents stale resurrection', () {
      final dir = Directory.systemTemp.createTempSync('shadow_gates_legacy_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final path = '${dir.path}${Platform.pathSeparator}shadow_gates_save.json';
      final legacy = saveJson(level: 3, silver: 30);
      File(path).writeAsStringSync(legacy);

      expect(legacy_io.loadLegacySave(path: path), legacy);
      expect(legacy_io.markLegacySaveMigrated(path: path), isTrue);
      expect(
        File(path).existsSync(),
        isTrue,
        reason: 'original file is preserved',
      );
      expect(File('$path.migrated').existsSync(), isTrue);
      expect(legacy_io.loadLegacySave(path: path), isNull);
    });
  });

  group('Atomic save import and validation', () {
    test('corrupt or invalid JSON does not partially mutate simulation', () {
      final sim = GameSimulation(seed: 5);
      sim.level = 4;
      sim.economy.silver = 44;
      final before = sim.exportSaveJson();

      final bad = '''
      {
        "version": 1,
        "level": 99,
        "economy": {"silver": 9999},
        "inventory": [
          {
            "id": "item_500_123",
            "name": "Bad Rarity",
            "slot": "weapon",
            "rarity": "not_a_rarity",
            "level": 1
          }
        ]
      }
      ''';
      expect(sim.importSaveJson(bad), isFalse);
      expect(sim.lastImportError, isNotNull);
      expect(sim.exportSaveJson(), before);

      expect(sim.importSaveJson('not json'), isFalse);
      expect(sim.exportSaveJson(), before);

      final wrongVersion = jsonEncode({'version': 2, 'level': 99});
      expect(sim.importSaveJson(wrongVersion), isFalse);
      expect(sim.exportSaveJson(), before);

      final hugeSilver = jsonEncode({
        'version': 1,
        'level': 99,
        'economy': {'silver': 1000000001},
      });
      expect(sim.importSaveJson(hugeSilver), isFalse);
      expect(sim.exportSaveJson(), before);
    });

    test('historical version 1 save with missing optional fields loads with defaults', () {
      final sim = GameSimulation(seed: 8);
      const legacy = '''
      {
        "version": 1,
        "level": 6,
        "economy": {"silver": 66}
      }
      ''';
      expect(sim.importSaveJson(legacy), isTrue);
      expect(sim.lastImportError, isNull);
      expect(sim.level, 6);
      expect(sim.economy.silver, 66);
      expect(sim.economy.gold, 180);
      expect(sim.sfxEnabled, isTrue);
      expect(sim.autoBattleEnabled, isFalse);
      expect(sim.currentTowerFloor, 1);
      expect(sim.dailyStreak, 0);
    });

    test('importing minimal historical v1 resets missing optional state to defaults', () {
      final sim = GameSimulation(seed: 13);
      sim.seenStoryIds.add('old_story');
      sim.claimedAchievementIds.add('ach_lv5');
      sim.skillRanks[SkillNode.bladeMastery] = 3;
      sim.hunterClass = HunterClass.monarch;
      sim.subEvolution = SubEvolution.nightblade;
      sim.baseStats = sim.baseStats.copyWith(str: 70);
      sim.sfxEnabled = false;
      sim.autoBattleEnabled = true;
      sim.autoAimEnabled = false;
      sim.hapticsEnabled = false;
      sim.currentTowerFloor = 9;
      sim.bestTowerFloor = 9;
      sim.dailyKills = 8;
      sim.economy.silver = 999;
      sim.economy.materials[ResourceKind.scrapIron] = 7;
      sim.inventory.add(
        const GearItem(
          id: 'item_999_1',
          name: 'Old Item',
          slot: EquipmentSlot.weapon,
          rarity: ItemRarity.epic,
          level: 9,
          bonusStats: HunterStats(),
        ),
      );

      const legacy = '{"version":1,"level":6,"economy":{"silver":66}}';
      expect(sim.importSaveJson(legacy), isTrue);
      expect(sim.level, 6);
      expect(sim.economy.silver, 66);
      expect(sim.economy.materials[ResourceKind.scrapIron], 0);
      expect(sim.equipped, isEmpty);
      expect(sim.inventory, isEmpty);
      expect(sim.shadows, isEmpty);
      expect(sim.seenStoryIds, isEmpty);
      expect(sim.claimedAchievementIds, isEmpty);
      expect(sim.skillRank(SkillNode.bladeMastery), 0);
      expect(sim.hunterClass, HunterClass.novice);
      expect(sim.subEvolution, SubEvolution.none);
      expect(sim.baseStats.str, 10);
      expect(sim.sfxEnabled, isTrue);
      expect(sim.autoBattleEnabled, isFalse);
      expect(sim.autoAimEnabled, isTrue);
      expect(sim.hapticsEnabled, isTrue);
      expect(sim.currentTowerFloor, 1);
      expect(sim.bestTowerFloor, 0);
      expect(sim.dailyKills, 0);
    });

    test('serial collision prevention after legacy import scans all ID collections', () {
      final sim = GameSimulation(seed: 12);
      const legacy = '''
      {
        "version": 1,
        "level": 10,
        "equipped": {
          "weapon": {
            "id": "item_100_555",
            "name": "Legacy Edge",
            "slot": "weapon",
            "rarity": "rare",
            "level": 10,
            "str": 5,
            "agi": 0,
            "vit": 0,
            "intl": 0,
            "per": 0,
            "weaponDamage": 12.0,
            "armorDefense": 0.0,
            "enhanceLevel": 0,
            "isCosmeticSpecial": false
          }
        },
        "inventory": [
          {
            "id": "item_42_1234",
            "name": "Legacy Ring",
            "slot": "ring",
            "rarity": "epic",
            "level": 4,
            "str": 0,
            "agi": 2,
            "vit": 0,
            "intl": 0,
            "per": 0,
            "weaponDamage": 0.0,
            "armorDefense": 0.0,
            "enhanceLevel": 0,
            "isCosmeticSpecial": false
          }
        ],
        "shadows": [
          {
            "id": "sh_77",
            "name": "Legacy Shadow",
            "sourceKind": "goblin",
            "rank": "e",
            "damage": 11.0,
            "maxHp": 95.0,
            "tier": "soldier"
          }
        ]
      }
      ''';
      expect(sim.importSaveJson(legacy), isTrue);
      expect(sim.nextSerial, greaterThan(100));

      sim.debugForceEpicDrop();
      final generated = sim.inventory.first;
      expect(generated.id, startsWith('item_101_'));
      expect(sim.inventory.where((item) => item.id == generated.id).length, 1);
    });
  });

  group('Daily reset calendar boundaries', () {
    void prime(GameSimulation sim, String key, {int streak = 3}) {
      sim.dailyDateKey = key;
      sim.dailyStreak = streak;
      sim.dailyKills = 10;
      sim.dailyGathers = 4;
      sim.dailyGates = 2;
      sim.dailyTrialClaimed = true;
      sim.economy.dailyClaimed = true;
    }

    test('consecutive day preserves streak and resets counters', () {
      final sim = GameSimulation(seed: 1);
      prime(sim, '2026-12-24');
      sim.ensureDailyReset(now: DateTime(2026, 12, 25, 0, 5));
      expect(sim.dailyStreak, 3);
      expect(sim.dailyKills, 0);
      expect(sim.dailyGathers, 0);
      expect(sim.dailyGates, 0);
      expect(sim.dailyTrialClaimed, isFalse);
      expect(sim.economy.dailyClaimed, isFalse);
    });

    test('one skipped day and multiple skipped days reset streak', () {
      final sim = GameSimulation(seed: 2);
      prime(sim, '2026-01-01');
      sim.ensureDailyReset(now: DateTime(2026, 1, 3, 8));
      expect(sim.dailyStreak, 0);

      prime(sim, '2026-01-01');
      sim.ensureDailyReset(now: DateTime(2026, 1, 10, 8));
      expect(sim.dailyStreak, 0);
    });

    test('month and year boundaries are calendar based', () {
      final sim = GameSimulation(seed: 3);
      prime(sim, '2026-12-31');
      sim.ensureDailyReset(now: DateTime(2027, 1, 1, 0, 1));
      expect(sim.dailyStreak, 3);
      expect(sim.dailyDateKey, '2027-1-1');

      prime(sim, '2026-12-30');
      sim.ensureDailyReset(now: DateTime(2027, 1, 1, 0, 1));
      expect(sim.dailyStreak, 0);

      prime(sim, '2026-01-31');
      sim.ensureDailyReset(now: DateTime(2026, 2, 1, 12));
      expect(sim.dailyStreak, 3);
    });

    test('leap-year boundaries follow actual calendar days', () {
      final sim = GameSimulation(seed: 4);
      prime(sim, '2024-02-28');
      sim.ensureDailyReset(now: DateTime(2024, 2, 29, 9));
      expect(sim.dailyStreak, 3);
      sim.ensureDailyReset(now: DateTime(2024, 3, 1, 9));
      expect(sim.dailyStreak, 3);

      prime(sim, '2024-02-28');
      sim.ensureDailyReset(now: DateTime(2024, 3, 1, 9));
      expect(
        sim.dailyStreak,
        0,
        reason: 'Feb 29 makes this a 2-day skip in leap years',
      );

      prime(sim, '2023-02-28');
      sim.ensureDailyReset(now: DateTime(2023, 3, 1, 9));
      expect(
        sim.dailyStreak,
        3,
        reason: 'Feb 28 -> Mar 1 is consecutive in non-leap years',
      );
    });

    test('DST transition dates and skipped days are unaffected', () {
      final sim = GameSimulation(seed: 5);
      // Spring-forward and fall-back windows in northern hemisphere calendars.
      prime(sim, '2024-03-09');
      sim.ensureDailyReset(now: DateTime(2024, 3, 10, 12));
      expect(sim.dailyStreak, 3);
      sim.ensureDailyReset(now: DateTime(2024, 3, 11, 12));
      expect(sim.dailyStreak, 3);

      prime(sim, '2024-03-09');
      sim.ensureDailyReset(now: DateTime(2024, 3, 11, 12));
      expect(sim.dailyStreak, 0);

      prime(sim, '2024-11-02');
      sim.ensureDailyReset(now: DateTime(2024, 11, 3, 12));
      expect(sim.dailyStreak, 3);
      sim.ensureDailyReset(now: DateTime(2024, 11, 4, 12));
      expect(sim.dailyStreak, 3);

      prime(sim, '2024-11-02');
      sim.ensureDailyReset(now: DateTime(2024, 11, 4, 12));
      expect(sim.dailyStreak, 0);
    });

    test(
      'clock moving backwards preserves streak and resets daily counters',
      () {
        final sim = GameSimulation(seed: 6);
        prime(sim, '2026-12-24');
        sim.ensureDailyReset(now: DateTime(2026, 12, 20, 10));
        expect(sim.dailyStreak, 3);
        expect(sim.dailyDateKey, '2026-12-20');
        expect(sim.dailyKills, 0);
      },
    );

    test('malformed date key resets streak safely', () {
      final sim = GameSimulation(seed: 7);
      prime(sim, '2024-2-30');
      sim.ensureDailyReset(now: DateTime(2024, 3, 1, 10));
      expect(sim.dailyStreak, 0);
      expect(sim.dailyDateKey, '2024-3-1');
    });
  });

  group('Loot probability edge handling', () {
    test(
      'negative, excessive, NaN and infinite bonuses are handled safely',
      () {
        for (final rank in GateRank.values) {
          final base = GameSimulation.computeAdjustedDropOdds(rank, 0);
          final max = GameSimulation.computeAdjustedDropOdds(rank, 0.90);

          for (final bonus in [-5.0, double.negativeInfinity, double.nan]) {
            final adjusted = GameSimulation.computeAdjustedDropOdds(
              rank,
              bonus,
            );
            expect(
              adjusted.values.fold<double>(0, (a, b) => a + b),
              closeTo(1.0, 1e-9),
            );
            for (final rarity in ItemRarity.values) {
              expect(adjusted[rarity], closeTo(base[rarity]!, 1e-12));
            }
          }

          for (final bonus in [0.90, 50.0, 1e9, double.infinity]) {
            final adjusted = GameSimulation.computeAdjustedDropOdds(
              rank,
              bonus,
            );
            expect(
              adjusted.values.fold<double>(0, (a, b) => a + b),
              closeTo(1.0, 1e-9),
            );
            expect(adjusted[ItemRarity.common]! >= 0, isTrue);
            expect(adjusted[ItemRarity.mythic]! >= 0, isTrue);
            for (final rarity in ItemRarity.values) {
              expect(adjusted[rarity], closeTo(max[rarity]!, 1e-12));
            }
          }

          expect(
            base[ItemRarity.common],
            closeTo(
              EconomyState.dungeonDropOdds(rank)[ItemRarity.common]!,
              1e-12,
            ),
          );
          if (rank == GateRank.red) {
            expect(base[ItemRarity.common], 0.0);
            expect(max[ItemRarity.common], 0.0);
          }
          final baseHigh =
              base[ItemRarity.epic]! +
              base[ItemRarity.legendary]! +
              base[ItemRarity.mythic]!;
          final maxHigh =
              max[ItemRarity.epic]! +
              max[ItemRarity.legendary]! +
              max[ItemRarity.mythic]!;
          expect(maxHigh, greaterThan(baseHigh));
          expect(
            max[ItemRarity.legendary]!,
            greaterThan(base[ItemRarity.legendary]!),
          );
          if (base[ItemRarity.mythic]! > 0) {
            expect(
              max[ItemRarity.mythic]!,
              greaterThan(base[ItemRarity.mythic]!),
            );
          } else {
            expect(max[ItemRarity.mythic], 0.0);
          }
        }
      },
    );

    test(
      'rarity roll boundaries never select zero-probability Common in RED',
      () {
        final odds = GameSimulation.computeAdjustedDropOdds(GateRank.red, 0.90);
        expect(odds[ItemRarity.common], 0.0);

        final mythic = odds[ItemRarity.mythic]!;
        final legendary = odds[ItemRarity.legendary]!;
        final epic = odds[ItemRarity.epic]!;
        final rare = odds[ItemRarity.rare]!;

        expect(GameSimulation.rollRarityFromOdds(odds, 0.0), ItemRarity.mythic);
        expect(
          GameSimulation.rollRarityFromOdds(odds, mythic - 1e-12),
          ItemRarity.mythic,
        );
        expect(
          GameSimulation.rollRarityFromOdds(odds, mythic),
          ItemRarity.legendary,
        );
        expect(
          GameSimulation.rollRarityFromOdds(odds, mythic + legendary - 1e-12),
          ItemRarity.legendary,
        );
        expect(
          GameSimulation.rollRarityFromOdds(odds, mythic + legendary),
          ItemRarity.epic,
        );
        expect(
          GameSimulation.rollRarityFromOdds(
            odds,
            mythic + legendary + epic + rare + 0.0001,
          ),
          ItemRarity.uncommon,
        );
        expect(
          GameSimulation.rollRarityFromOdds(odds, 1.0),
          ItemRarity.uncommon,
        );
        expect(
          GameSimulation.rollRarityFromOdds(odds, double.nan),
          isNot(ItemRarity.common),
        );
      },
    );

    test('deterministic seeded RED rolls at max luck never yield Common', () {
      final sim = GameSimulation(seed: 777);
      sim.baseStats = sim.baseStats.copyWith(per: 60);
      sim.skillRanks[SkillNode.fortuneEye] = 3;
      sim.applyCommand(
        const GameCommand(
          type: CommandType.changeClass,
          hunterClass: HunterClass.monarch,
        ),
      );

      const samples = 5000;
      final counts = <ItemRarity, int>{
        for (final rarity in ItemRarity.values) rarity: 0,
      };
      for (var i = 0; i < samples; i++) {
        final rarity = sim.debugRollRarity(GateRank.red);
        counts[rarity] = counts[rarity]! + 1;
      }

      expect(counts[ItemRarity.common], 0);
      expect(counts.values.fold<int>(0, (a, b) => a + b), samples);
      for (final rarity in ItemRarity.values) {
        if (rarity == ItemRarity.common) continue;
        expect(
          counts[rarity]!,
          greaterThan(0),
          reason: '$rarity should be reachable',
        );
      }
    });
  });

  group('GameController save version and import recovery', () {
    setUp(SaveStore.resetForTesting);
    tearDown(SaveStore.resetForTesting);

    test(
      'failed save does not mark version saved and retry succeeds',
      () async {
        var shouldFail = true;
        String? persisted;
        SaveStore.configureForTesting(
          reader: (key) async => persisted,
          writer: (key, value) async {
            if (shouldFail) return false;
            persisted = value;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final controller = GameController(simulation: GameSimulation(seed: 31));
        controller.sim.economy.silver = 321;
        controller.sim.saveVersion++;
        controller.send(const GameCommand(type: CommandType.move));
        await SaveStore.waitForIdle();

        expect(
          controller.lastSavedSimVersion,
          lessThan(controller.sim.saveVersion),
        );
        expect(SaveStore.hasPendingSave, isTrue);
        expect(SaveStore.lastError, isNotNull);
        expect(persisted, isNull);

        shouldFail = false;
        expect(await controller.retryPendingSave(), isTrue);
        expect(controller.lastSavedSimVersion, controller.sim.saveVersion);
        expect(SaveStore.hasPendingSave, isFalse);
        expect(SaveStore.lastError, isNull);

        final restored = GameSimulation(seed: 99);
        expect(restored.importSaveJson(persisted!), isTrue);
        expect(restored.economy.silver, 321);
      },
    );

    test(
      'corrupt import is reported, preserve original and blocks auto-save',
      () async {
        const corrupt = '{"version":1,"level":"broken"}';
        var writerCalls = 0;
        SaveStore.configureForTesting(
          reader: (key) async => corrupt,
          writer: (key, value) async {
            writerCalls++;
            return true;
          },
          retryDelays: const [],
        );
        await SaveStore.init();

        final controller = GameController(simulation: GameSimulation(seed: 32));
        expect(controller.saveLoadError, isNotNull);
        expect(controller.isSaveBlocked, isTrue);
        expect(SaveStore.load(), corrupt);

        controller.sim.economy.silver = 9999;
        controller.sim.saveVersion++;
        controller.send(const GameCommand(type: CommandType.move));
        await SaveStore.waitForIdle();

        expect(writerCalls, 0);
        expect(SaveStore.load(), corrupt);
        expect(
          controller.lastSavedSimVersion,
          lessThan(controller.sim.saveVersion),
        );
      },
    );
  });
}
