import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/asset_manifest.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/economy.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/world_map_patch.dart';
import 'package:shadow_gates/core/systems/dungeon_generator.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/engine/catalog_sync.dart';
import 'package:shadow_gates/engine/game_controller.dart';
import 'package:shadow_gates/engine/locale_sync.dart';
import 'package:shadow_gates/engine/save_store.dart';

void main() {
  tearDown(() {
    GameCatalog.clear();
    AppLocale.clearOverrides();
    AppLocale.setLanguage(AppLanguage.ar);
  });

  test('legacy delivery fixtures from 804988a remain readable offline', () {
    final world = WorldMapPatch.parsePublished(
      File('test/fixtures/engine/world.json').readAsStringSync(),
    );
    final manifest = AssetManifest.parse(
      File('test/fixtures/engine/manifest.json').readAsStringSync(),
    );
    expect(world.revision, 13);
    expect(world.maps.keys, containsAll(['city_main', 'wilderness_north']));
    expect(manifest.revision, 17);
    expect(manifest.assets['char.hunter.novice']?.bytes, 254696);
  });

  group('GameCatalog & CatalogSync', () {
    const validCatalog = '''
{
  "schemaVersion": 1,
  "revision": 2,
  "gates": {
    "d": {"unlockLevel": 15, "prevClears": 12, "waves": 5}
  },
  "dropOdds": {
    "e": {"common": 50.0, "uncommon": 30.0, "rare": 15.0, "epic": 4.0, "legendary": 1.0, "mythic": 0.0}
  },
  "forge": {
    "rare": {"shards": 40, "gold": 900}
  },
  "enemies": {
    "goblin": {"baseHp": 75, "baseDmg": 14, "speed": 2.6}
  },
  "skills": {
    "bladeMastery": {"maxRank": 12, "perRankPct": 5.0}
  }
}
''';

    test('validates and applies live overrides without breaking fallbacks', () async {
      final persisted = <String>[];
      final sync = CatalogSync(
        persistJson: (raw) async => persisted.add(raw),
        fetchText: (_) async => validCatalog,
      );

      expect(GateRank.d.unlockLevel, 10);
      expect(GameSimulation.craftShardCost(ItemRarity.rare), 25);
      expect(DungeonGenerator.generate(GateRank.d, seed: 1).totalWaves, 4);
      expect(GameSimulation.skillMaxRank(SkillNode.bladeMastery), 10);

      await sync.refresh();

      expect(sync.status, ContentSyncStatus.current);
      expect(persisted.length, 1);
      expect(GateRank.d.unlockLevel, 15);
      expect(GateRank.d.requiredPrevClears, 12);
      expect(DungeonGenerator.generate(GateRank.d, seed: 1).totalWaves, 5);
      expect(GameSimulation.skillMaxRank(SkillNode.bladeMastery), 12);
      expect(GameSimulation.craftShardCost(ItemRarity.rare), 40);
      expect(GameSimulation.craftGoldCost(ItemRarity.rare), 900);
      expect(EconomyState.dungeonDropOdds(GateRank.e)[ItemRarity.rare], closeTo(0.15, 1e-6));
      // Unoverridden rank keeps compiled default.
      expect(GateRank.c.unlockLevel, 22);
      expect(GameCatalog.active?.enemies['goblin']?.baseHp, 75);
      expect(GameCatalog.active?.enemies['goblin']?.speed, 2.6);
    });

    test('failed catalog writes keep gameplay at its cached revision', () async {
      final sync = CatalogSync(
        cachedJson: '{"schemaVersion":1,"revision":1}',
        persistJson: (_) async => throw Exception('Storage unavailable'),
        fetchText: (_) async => validCatalog,
      );
      await sync.refresh();
      expect(sync.status, ContentSyncStatus.failed);
      expect(sync.catalog?.revision, 1);
      expect(GateRank.d.unlockLevel, 10);
    });

    test('rejects dropOdds that do not sum to 100%', () {
      const badCatalog = '''
{
  "schemaVersion": 1,
  "revision": 3,
  "dropOdds": {
    "e": {"common": 50.0, "uncommon": 30.0, "rare": 10.0, "epic": 0.0, "legendary": 0.0, "mythic": 0.0}
  }
}
''';
      expect(() => GameCatalog.parse(badCatalog), throwsFormatException);
    });

    test('rejects revision downgrade on refresh', () async {
      final sync = CatalogSync(
        cachedJson: validCatalog,
        persistJson: (_) async {},
        fetchText: (_) async => '{"schemaVersion": 1, "revision": 1}',
      );
      await sync.refresh();
      expect(sync.status, ContentSyncStatus.failed);
      expect(sync.catalog?.revision, 2);
    });
  });

  group('Skill rank compatibility', () {
    const node = SkillNode.shadowSwiftness;
    const upgrade = GameCommand(
      type: CommandType.upgradeSkillNode,
      skillNode: node,
    );
    const legacySave =
        '{"version":1,"level":6,"skillRanks":{"shadowSwiftness":3}}';
    const highCap = '''
      {"schemaVersion":1,"revision":2,"skills":{"shadowSwiftness":{"maxRank":50}}}
    ''';
    const lowCap = '''
      {"schemaVersion":1,"revision":3,"skills":{"shadowSwiftness":{"maxRank":4}}}
    ''';

    test(
      'earned ranks round-trip and the dash command has a cooldown floor',
      () {
        GameCatalog.apply(GameCatalog.parse(highCap));
        final sim = GameSimulation(seed: 7);
        expect(sim.importSaveJson(legacySave), isTrue);
        expect(sim.skillRank(node), 3);
        sim.skillPoints = 50;
        for (final target in [4, 10, 20, 50]) {
          while (sim.skillRank(node) < target && sim.skillPoints > 0) {
            final previousRank = sim.skillRank(node);
            sim.applyCommand(upgrade);
            expect(sim.skillRank(node), previousRank + 1);
          }
          final restored = GameSimulation(seed: 7);
          expect(restored.importSaveJson(sim.exportSaveJson()), isTrue);
          expect(restored.skillRank(node), target);
          expect(restored.skillPoints, 53 - target);
          final expected = switch (target) {
            4 => 1.28,
            10 => 0.8,
            _ => 0.2,
          };
          expect(
            restored.cooldownDuration(SkillId.dash),
            closeTo(expected, 1e-9),
          );
        }
        sim.applyCommand(upgrade);
        expect(sim.skillRank(node), 50);
        expect(sim.skillPoints, 3);
        sim.enterGate(GateRank.e);
        sim.applyCommand(
          const GameCommand(type: CommandType.skill, skill: SkillId.dash),
        );
        expect(sim.skillCooldowns[SkillId.dash], 0.2);
        expect(sim.dashTimer, 0.2);
      },
    );

    test(
      'downgrade and offline relaunch preserve earned ranks for rollback',
      () async {
        addTearDown(SaveStore.resetForTesting);
        GameCatalog.apply(GameCatalog.parse(highCap));
        final sim = GameSimulation(seed: 7);
        expect(sim.importSaveJson(legacySave), isTrue);
        sim.skillPoints = 50;
        for (var i = 0; i < 47; i++) {
          sim.applyCommand(upgrade);
        }
        final originalSpeed = sim.derived.moveSpeed;
        GameCatalog.apply(GameCatalog.parse(lowCap));
        sim.tick(0);
        expect(sim.effectiveSkillRank(node), 4);
        expect(sim.derived.moveSpeed, lessThan(originalSpeed));
        expect(sim.cooldownDuration(SkillId.dash), closeTo(1.28, 1e-9));
        sim.applyCommand(upgrade);
        expect(sim.skillPoints, 3);

        String? diskSave;
        SaveStore.configureForTesting(
          reader: (key) async => key == SaveStore.saveKey ? diskSave : null,
          writer: (key, value) async {
            if (key == SaveStore.saveKey) diskSave = value;
            return true;
          },
        );
        await SaveStore.init();
        expect(await SaveStore.save(sim.exportSaveJson()), isTrue);
        GameCatalog.clear();
        expect(await SaveStore.reloadPersisted(), diskSave);
        final controller = GameController(simulation: GameSimulation(seed: 7));
        addTearDown(controller.dispose);
        expect(controller.isSaveBlocked, isFalse);
        expect(controller.sim.skillRank(node), 50);
        expect(controller.sim.effectiveSkillRank(node), 10);
        expect(controller.sim.cooldownDuration(SkillId.dash), 0.8);

        GameCatalog.apply(GameCatalog.parse(highCap));
        controller.sim.tick(0);
        expect(controller.sim.effectiveSkillRank(node), 50);
        expect(controller.sim.derived.moveSpeed, originalSpeed);
        expect(controller.sim.skillPoints, 3);
      },
    );

    test(
      'out-of-range or non-integer ranks leave existing progress intact',
      () {
        final sim = GameSimulation(seed: 7);
        expect(sim.importSaveJson(legacySave), isTrue);
        for (final rank in [-1, 51, 3.5]) {
          final invalid = jsonEncode({
            'version': 1,
            'level': 99,
            'skillRanks': {node.name: rank},
          });
          expect(sim.importSaveJson(invalid), isFalse);
          expect(sim.lastImportError, contains('skillRanks.${node.name}'));
          expect(sim.level, 6);
          expect(sim.skillRank(node), 3);
        }
      },
    );
  });

  group('LocaleSync & AppLocale overrides', () {
    const validLocale = '''
{
  "schemaVersion": 1,
  "revision": 2,
  "strings": {
    "region_city_main": {"en": "Obsidian Citadel", "ar": "قلعة الأوبسيديان"},
    "rank_e": {"en": "Emerald Goblin Gate", "ar": ""}
  }
}
''';

    test('a newer locale restores default map names across restarts', () async {
      final cached = File('test/fixtures/engine/map_names.json').readAsStringSync();
      final reset = jsonDecode(cached) as Map<String, dynamic>;
      reset['revision'] = 6;
      reset['strings'].remove('region_city_main');
      reset['strings']['shadow_forest'] = {'note': 'forest'};
      String? saved;
      final sync = LocaleSync(
        cachedJson: cached,
        persistJson: (raw) async => saved = raw,
        fetchText: (_) async => jsonEncode(reset),
      );
      addTearDown(sync.dispose);
      AppLocale.setLanguage(AppLanguage.en);
      expect(AppLocale.t('shadow_forest'), 'Whispering Woods');
      await sync.refresh();
      expect(sync.status, LocaleSyncStatus.current);
      expect(AppLocale.t('region_city_main'), 'Main City');
      expect(AppLocale.t('shadow_forest'), 'shadow_forest');
      AppLocale.clearOverrides();
      final restarted = LocaleSync(cachedJson: saved, persistJson: (_) async {});
      addTearDown(restarted.dispose);
      expect(restarted.revision, 6);
      expect(AppLocale.t('shadow_forest'), 'shadow_forest');
      expect(AppLocale.t('rank_e'), 'Trial');
    });

    test('failed translation writes preserve cached labels and count', () async {
      final sync = LocaleSync(
        cachedJson: validLocale,
        persistJson: (_) async => throw Exception('Storage unavailable'),
        fetchText: (_) async => '{"schemaVersion":1,"revision":3,"strings":{}}',
      );
      await sync.refresh();
      expect(sync.status, LocaleSyncStatus.failed);
      expect(sync.revision, 2);
      expect(sync.loadedCount, 2);
      AppLocale.setLanguage(AppLanguage.en);
      expect(AppLocale.t('region_city_main'), 'Obsidian Citadel');
    });

    test('applies AR/EN overrides and falls back cleanly when cleared', () async {
      final persisted = <String>[];
      final sync = LocaleSync(
        persistJson: (raw) async => persisted.add(raw),
        fetchText: (_) async => validLocale,
      );

      await sync.refresh();
      expect(sync.status, LocaleSyncStatus.current);
      expect(persisted.length, 1);

      AppLocale.setLanguage(AppLanguage.ar);
      expect(AppLocale.t('region_city_main'), 'قلعة الأوبسيديان');
      // Blank AR falls back to override EN.
      expect(AppLocale.t('rank_e'), 'Emerald Goblin Gate');

      AppLocale.setLanguage(AppLanguage.en);
      expect(AppLocale.t('region_city_main'), 'Obsidian Citadel');

      AppLocale.clearOverrides();
      expect(AppLocale.t('region_city_main'), 'Main City');
    });
  });
}
