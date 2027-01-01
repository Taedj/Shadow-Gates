import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/entity.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/game_catalog.dart';
import 'package:shadow_gates/core/models/item.dart';
import 'package:shadow_gates/core/models/quest.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/systems/simulation.dart';

void main() {
  const limit = 1000000000;
  final catalog = File(
    'test/fixtures/solo_campaign/content/gameplay/catalog.json',
  ).readAsStringSync();
  const craft = GameCommand(
    type: CommandType.craftGuaranteedGear,
    targetRarity: ItemRarity.epic,
    designId: 'glass_mail',
  );
  const bulk = GameCommand(
    type: CommandType.salvageByRarity,
    targetRarity: ItemRarity.epic,
  );
  late GameSimulation sim;

  void salvage(GearItem item) {
    sim.applyCommand(
      GameCommand(type: CommandType.salvageItem, itemId: item.id),
    );
  }

  setUp(() {
    GameCatalog.apply(GameCatalog.parse(catalog));
    sim = GameSimulation()..level = 52;
  });
  tearDown(GameCatalog.clear);

  test('daily and pass receipts wait for room and pay once after reload', () {
    const gift = GameCommand(type: CommandType.claimDailyBonus);
    const trial = GameCommand(type: CommandType.claimDailyTrial);
    sim
      ..dailyKills = 10
      ..dailyGathers = 3
      ..dailyGates = 1
      ..dailyStreak = 6;
    sim.economy
      ..gateKeys = limit
      ..seasonXp = 1000000000000;
    final before = sim.exportSaveJson();
    sim.applyCommand(gift);
    sim.applyCommand(trial);
    expect(sim.claimPassReward(1), isFalse);
    expect(sim.exportSaveJson(), before);
    expect(sim.statusBanner, AppLocale.t('reward_full'));

    sim.economy.gateKeys -= 6;
    sim.applyCommand(gift);
    sim.applyCommand(trial);
    expect(sim.claimPassReward(1), isTrue);
    expect(sim.economy.gateKeys, limit);
    expect(sim.inventory.single.rarity, ItemRarity.legendary);
    final save = sim.exportSaveJson();
    sim = GameSimulation();
    expect(sim.importSaveJson(save), isTrue, reason: sim.lastImportError);
    sim.economy.gateKeys -= 6;
    sim.applyCommand(gift);
    sim.applyCommand(trial);
    expect(sim.claimPassReward(1), isFalse);
    expect(sim.economy.gateKeys, limit - 6);
    expect(sim.inventory, hasLength(1));
  });

  test(
    'a full wallet preserves purchases, ingredients and dismissed Shadows',
    () {
      sim.economy
        ..gold = limit
        ..silver = limit
        ..gateKeys = limit
        ..shadowShards = limit
        ..hpPotions = limit
        ..mpPotions = limit;
      sim.economy.materials.addAll({
        ResourceKind.scrapIron: 3,
        ResourceKind.venomGland: 2,
        ResourceKind.manaHerb: 1,
      });
      sim.shadows.add(
        ShadowUnit(
          id: 'shadow_test',
          name: 'Vex',
          sourceKind: EnemyKind.goblin,
          rank: GateRank.e,
          damage: 12,
          maxHp: 90,
          x: 0,
          y: 0,
        ),
      );
      final before = sim.exportSaveJson();
      for (final command in const [
        GameCommand(type: CommandType.buyKeyPack),
        GameCommand(type: CommandType.convertSilverToGold),
        GameCommand(type: CommandType.craftPotion),
        GameCommand(type: CommandType.craftPotion, isHpPotion: false),
        GameCommand(type: CommandType.dismissShadow, shadowId: 'shadow_test'),
      ]) {
        sim.applyCommand(command);
        expect(
          sim.statusBanner,
          AppLocale.t('reward_full'),
          reason: command.type.name,
        );
        expect(sim.exportSaveJson(), before);
      }
      expect(sim.refineScrapToSilver(), isFalse);
      expect(sim.refineRareMatToShards(), isFalse);
      expect(sim.exportSaveJson(), before);
      sim.economy.silver -= 45;
      sim.economy.shadowShards -= 4;
      expect(sim.refineScrapToSilver(), isTrue);
      expect(sim.refineRareMatToShards(), isTrue);
      expect(GameSimulation.validateSaveJson(sim.exportSaveJson()), isNull);
    },
  );

  test('gathering waits for both material and silver capacity', () {
    sim.enterGate(GateRank.e);
    sim.dismissStory();
    final node = ResourceNode(
      id: 'scrap',
      kind: ResourceKind.scrapIron,
      x: sim.playerX,
      y: sim.playerY,
      amount: 2,
      silverBonus: 20,
    );
    sim.resourceNodes
      ..clear()
      ..add(node);
    sim.economy.materials[node.kind] = limit - 1;
    sim.tick(0.05);
    expect(node.collected, isFalse);
    expect(sim.economy.silver, 0);
    sim.economy.materials[node.kind] = limit - 2;
    sim.economy.silver = limit - 19;
    sim.tick(0.05);
    expect(node.collected, isFalse);
    expect(sim.dailyGathers, 0);
    sim.economy.silver--;
    sim.tick(0.05);
    sim.tick(0.05);
    expect(node.collected, isTrue);
    expect(sim.dailyGathers, 1);
    expect(sim.economy.silver, limit);
    expect(sim.economy.materials[node.kind], limit);
    expect(GameSimulation.validateSaveJson(sim.exportSaveJson()), isNull);
  });

  test('Glass Mail cannot generate currency after enhancement, reload and rollback', () {
    sim.applyCommand(craft);
    final piece = sim.inventory.single;
    expect(piece.designId, 'glass_mail');
    expect(piece.salvageGold, 11);
    expect(piece.salvageShards, 0);
    sim.applyCommand(
      GameCommand(type: CommandType.equipItem, itemId: piece.id),
    );
    sim.applyCommand(
      const GameCommand(
        type: CommandType.enhanceSlot,
        slot: EquipmentSlot.armor,
      ),
    );
    final saved = sim.exportSaveJson();
    GameCatalog.clear();
    sim = GameSimulation();
    expect(sim.importSaveJson(saved), isTrue);
    final enhanced = sim.equipped[EquipmentSlot.armor]!;
    expect(enhanced.enhanceLevel, 1);
    final original = sim.inventory.single;
    sim.applyCommand(
      GameCommand(type: CommandType.equipItem, itemId: original.id),
    );
    final gold = sim.economy.gold;
    final shards = sim.economy.shadowShards;
    salvage(enhanced);
    expect(sim.inventory, isEmpty);
    expect(sim.economy.gold, gold + 11);
    expect(sim.economy.shadowShards, shards);
  });

  test(
    'bulk salvage handles free and discounted recipes alongside ordinary loot',
    () {
      final original = sim.equipped[EquipmentSlot.weapon]!;
      final legacy = GearItem.fromJson(original.toJson());
      expect(legacy.salvageGold, 23);
      expect(legacy.salvageShards, 1);
      sim.applyCommand(craft);
      final data = jsonDecode(catalog);
      data['forge']['epic'] = {'gold': 0, 'shards': 0};
      GameCatalog.apply(GameCatalog.parse(jsonEncode(data)));
      sim.applyCommand(
        const GameCommand(
          type: CommandType.craftGuaranteedGear,
          targetRarity: ItemRarity.epic,
        ),
      );
      final free = GearItem.fromJson(sim.inventory.first.toJson());
      expect((free.salvageGold, free.salvageShards), (0, 0));
      sim.inventory.add(legacy);
      final before = (sim.economy.gold, sim.economy.shadowShards);
      sim.applyCommand(bulk);
      expect(sim.inventory, isEmpty);
      expect(sim.economy.gold, before.$1 + 11 + 23);
      expect(sim.economy.shadowShards, before.$2 + 1);
    },
  );

  test('a malformed forge price cannot replace the current save', () {
    sim.applyCommand(craft);
    final saved = sim.exportSaveJson();
    for (final invalid in [
      {'gold': -1, 'shards': 1},
      {'gold': 12},
      {'gold': 12, 'shards': 1000001},
      {'gold': 1.5, 'shards': 1},
    ]) {
      final data = jsonDecode(saved);
      data['inventory'][0]['forgeCost'] = invalid;
      expect(sim.importSaveJson(jsonEncode(data)), isFalse);
      expect(sim.exportSaveJson(), saved);
    }
  });

  test(
    'salvage credits the whole batch or retains every item at the wallet limit',
    () {
      sim.applyCommand(craft);
      sim.applyCommand(craft);
      final pieces = sim.inventory.toList();
      sim.economy.gold = 999999989;
      sim.applyCommand(bulk);
      expect(sim.inventory, pieces);
      expect(sim.economy.gold, 999999989);
      salvage(pieces.first);
      expect(sim.economy.gold, 1000000000);
      salvage(pieces.last);
      expect(sim.inventory, [pieces.last]);
      expect(GameSimulation.validateSaveJson(sim.exportSaveJson()), isNull);
    },
  );

  test('a paid Gate reserves its loot slots before charging the key', () {
    sim.economy.gateClears['e'] = 10;
    final filler = sim.equipped.values.first;
    sim.inventory.addAll(List.filled(99999, filler));
    final keys = sim.economy.gateKeys;
    sim.enterGate(GateRank.d);
    expect(sim.phase, GamePhase.hub);
    expect(sim.economy.gateKeys, keys);
    expect(sim.statusBanner, AppLocale.t('gear_space', {'n': '1'}));
    sim.inventory.removeLast();
    sim.enterGate(GateRank.d);
    expect(sim.phase, GamePhase.inDungeon);
    final before = (
      sim.economy.gold,
      sim.economy.manaCrystals,
      sim.economy.shadowShards,
    );
    sim.applyCommand(craft);
    sim.applyCommand(const GameCommand(type: CommandType.summonRelic));
    expect((
      sim.economy.gold,
      sim.economy.manaCrystals,
      sim.economy.shadowShards,
    ), before);
    expect(sim.economy.pityCounter, 0);
    sim.currentWave = sim.layout.totalWaves;
    sim.enemies.clear();
    sim.tick(0.05);
    expect(sim.phase, GamePhase.victory);
    expect(sim.inventory.length, 100000);
    expect(sim.inventory.skip(99998), sim.lastRunLoot);
    sim.returnToHub();
    sim.enterTowerFloor();
    expect(sim.phase, GamePhase.hub);
    sim.dailyKills = 10;
    sim.dailyGathers = 3;
    sim.dailyStreak = 6;
    expect(sim.dailyTrialReady, isTrue);
    sim.applyCommand(const GameCommand(type: CommandType.claimDailyTrial));
    expect(sim.dailyStreak, 6);
    expect(sim.dailyTrialReady, isTrue);
    sim.inventory.removeLast();
    sim.applyCommand(const GameCommand(type: CommandType.claimDailyTrial));
    expect(sim.dailyStreak, 7);
    expect(sim.inventory.length, 100000);
  });

  test(
    'full currency and boss material balances survive a Gate clear and reload',
    () {
      sim.economy
        ..gold = 1000000000
        ..silver = 1000000000
        ..gateKeys = 1000000000
        ..manaCrystals = 1000000000
        ..seasonXp = 1000000000000;
      sim.economy.materials[ResourceKind.scrapIron] = 999999999;
      sim.enterGate(GateRank.e);
      for (var i = 0; i < 10 && sim.phase == GamePhase.inDungeon; i++) {
        sim.dismissStory();
        sim.debugClearWave();
        sim.tick(0.05);
      }
      expect(sim.phase, GamePhase.victory);
      final restored = GameSimulation();
      expect(
        restored.importSaveJson(sim.exportSaveJson()),
        isTrue,
        reason: restored.lastImportError,
      );
      expect(restored.economy.gold, 1000000000);
      expect(restored.economy.materials[ResourceKind.scrapIron], 1000000000);
      expect(restored.inventory, hasLength(2));
    },
  );

  test('a Tower retreat consumes neither an item slot nor a pity roll', () {
    sim.inventory.addAll(List.filled(99999, sim.equipped.values.first));
    sim.enterTowerFloor();
    sim.applyCommand(craft);
    expect(sim.inventory, hasLength(99999));
    sim.returnToHub();
    expect(sim.economy.rankDropPity[GateRank.e.name], 0);
    expect(sim.bestTowerFloor, 0);
    sim.enterTowerFloor();
    sim.enemies.clear();
    sim.tick(0.05);
    expect(sim.inventory.last, sim.lastRunLoot.single);
    expect(sim.inventory, hasLength(100000));
  });
}
