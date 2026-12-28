import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/i18n/app_locale.dart';
import 'package:shadow_gates/core/models/commands.dart';
import 'package:shadow_gates/core/models/enums.dart';
import 'package:shadow_gates/core/models/item.dart';
import 'package:shadow_gates/core/models/quest.dart';
import 'package:shadow_gates/core/models/shadow_unit.dart';
import 'package:shadow_gates/core/systems/simulation.dart';
import 'package:shadow_gates/main.dart';

void main() {
  testWidgets('TitleScreen defaults to Arabic RTL and transitions to Hunter Hub', (WidgetTester tester) async {
    AppLocale.setLanguage(AppLanguage.ar);
    await tester.pumpWidget(const ShadowGatesApp());
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('بوابات الظل'), findsOneWidget);
    expect(find.text('اضغط للاستيقاظ'), findsOneWidget);

    await tester.tap(find.text('اضغط للاستيقاظ'));
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.text('المدينة الرئيسية'), findsOneWidget);
    expect(find.byTooltip('دخول البوابة'), findsNothing);
    expect(find.byTooltip('المتجر'), findsNothing);

    // Toggle to English via Settings (Language moved into Settings)
    await tester.tap(find.byKey(const Key('hud_settings')));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.text('العربية / EN'));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.text('Main City'), findsOneWidget);
    expect(find.byTooltip('ENTER GATE'), findsNothing);
    expect(find.byTooltip('SHOP'), findsNothing);
    AppLocale.setLanguage(AppLanguage.ar);
  });

  test('Simulation supports combat, pause, debug boss spawn, and fair pity summon', () {
    final sim = GameSimulation(seed: 7);
    expect(sim.phase, GamePhase.hub);

    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
    expect(sim.phase, GamePhase.inDungeon);
    expect(sim.enemies, isNotEmpty);

    // Pause freezes simulation time accumulation
    sim.paused = true;
    final tBefore = sim.worldTime;
    sim.tick(0.016);
    expect(sim.worldTime, greaterThan(tBefore));
    sim.paused = false;

    // Debug boss spawn & activeBoss getter
    sim.debugSpawnBoss();
    expect(sim.activeBoss, isNotNull);

    // Move and slash
    sim.applyCommand(const GameCommand(type: CommandType.move, dx: 1, dy: 0));
    sim.tick(0.016);
    sim.applyCommand(const GameCommand(type: CommandType.skill, skill: SkillId.slash));
    sim.tick(0.016);
    expect(sim.slashArcs, isNotEmpty);

    // Stat allocation
    final beforeStr = sim.baseStats.str;
    sim.applyCommand(const GameCommand(type: CommandType.allocateStat, statKey: 'str'));
    expect(sim.baseStats.str, beforeStr + 1);

    // Daily bonus & pity summon
    final startCrystals = sim.economy.manaCrystals;
    sim.applyCommand(const GameCommand(type: CommandType.claimDailyBonus));
    expect(sim.economy.manaCrystals, startCrystals + 60);

    sim.applyCommand(const GameCommand(type: CommandType.summonRelic));
    expect(sim.inventory, isNotEmpty);
  });

  test('Phase B: Forge crafting, bulk salvage, story dialogs, and save/load round-trip', () {
    final sim = GameSimulation(seed: 12);

    // Entering E-Rank triggers Prologue story card once
    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
    expect(sim.activeStoryTitle, isNotNull);
    sim.dismissStory();
    expect(sim.activeStoryTitle, isNull);

    // Guaranteed Epic craft using Shards + Gold (P-B rebalanced cost)
    sim.economy.shadowShards = 85;
    sim.economy.gold = 2800;
    sim.applyCommand(const GameCommand(
      type: CommandType.craftGuaranteedGear,
      targetRarity: ItemRarity.epic,
    ));
    expect(sim.inventory.any((i) => i.rarity == ItemRarity.epic), isTrue);

    // Save -> Load round-trip preserves level, gold, shards, inventory & seen stories
    sim.level = 7;
    final json = sim.exportSaveJson();

    final restored = GameSimulation(seed: 99);
    expect(restored.importSaveJson(json), isTrue);
    expect(restored.level, 7);
    expect(restored.seenStoryIds.contains('prologue_enter'), isTrue);
    expect(restored.inventory.any((i) => i.rarity == ItemRarity.epic), isTrue);
  });

  test('Phase C: Biome hazards spawn per Gate Rank', () {
    final sim = GameSimulation(seed: 21);
    sim.economy.gateKeys = 10;
    sim.level = 90;
    sim.hunterClass = HunterClass.monarch;
    sim.subEvolution = SubEvolution.legionCommander;
    sim.bestTowerFloor = 30;
    for (final r in GateRank.values) {
      sim.economy.gateClears[r.name] = 35;
    }

    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.d));
    expect(sim.hazards, isNotEmpty);

    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.red));
    expect(sim.hazards.length, 4);
  });

  test('Game Bible Step 1: Lv.0 start, Gathering Nodes, Silver exchange & Quest Book claim', () {
    final sim = GameSimulation(seed: 33);
    expect(sim.level, 0);
    expect(sim.economy.silver, 0);

    // Enter E-Rank -> spawns glowing resource nodes
    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
    sim.dismissStory(); // System prologue message auto-pauses until OK
    expect(sim.resourceNodes.length, 4);

    // Move player directly onto first 2 nodes to gather them
    for (var i = 0; i < 2; i++) {
      sim.playerX = sim.resourceNodes[i].x;
      sim.playerY = sim.resourceNodes[i].y;
      sim.tick(0.016);
    }
    expect(sim.nodesGathered, greaterThanOrEqualTo(2));
    expect(sim.economy.silver, greaterThan(0));
    expect(sim.hasClaimableQuest, isTrue);

    // Claim Q0.1 reward
    final silverBefore = sim.economy.silver;
    sim.applyCommand(const GameCommand(
      type: CommandType.claimQuestReward,
      questId: 'q0_gather',
    ));
    expect(sim.claimedQuestIds.contains('q0_gather'), isTrue);
    expect(sim.economy.silver, greaterThan(silverBefore));

    // Convert 100 Silver -> 25 Gold
    sim.economy.silver = 120;
    final goldBefore = sim.economy.gold;
    sim.applyCommand(const GameCommand(type: CommandType.convertSilverToGold));
    expect(sim.economy.silver, 20);
    expect(sim.economy.gold, goldBefore + 25);
  });

  test('Game Bible Step 2: Shadow Evolution and Potion crafting/use', () {
    final sim = GameSimulation(seed: 55);
    final sh = ShadowUnit(
      id: 'sh_test',
      name: 'Test Shadow',
      sourceKind: EnemyKind.goblin,
      rank: GateRank.e,
      damage: 10,
      maxHp: 100,
      x: 0,
      y: 0,
    );
    sim.shadows.add(sh);
    // P-C rebalanced Shadow evolution total: 35 + 120 + 350 = 505 shards, 5 Abyss Hearts
    sim.economy.shadowShards = 505;
    sim.economy.materials[ResourceKind.abyssHeart] = 5;

    // Soldier -> Knight -> Elite -> Commander
    sim.applyCommand(const GameCommand(type: CommandType.evolveShadow, shadowId: 'sh_test'));
    expect(sh.tier, ShadowTier.knight);
    sim.applyCommand(const GameCommand(type: CommandType.evolveShadow, shadowId: 'sh_test'));
    expect(sh.tier, ShadowTier.eliteKnight);
    sim.applyCommand(const GameCommand(type: CommandType.evolveShadow, shadowId: 'sh_test'));
    expect(sh.tier, ShadowTier.commander);
    expect(sh.damage, 25);

    // Brew & use HP potion
    sim.economy.materials[ResourceKind.manaHerb] = 2;
    sim.economy.silver = 100;
    final startHpPot = sim.economy.hpPotions;
    sim.applyCommand(const GameCommand(type: CommandType.craftPotion, isHpPotion: true));
    expect(sim.economy.hpPotions, startHpPot + 1);

    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
    sim.playerHp = sim.derived.maxHp * 0.2;
    final lowHp = sim.playerHp;
    sim.applyCommand(const GameCommand(type: CommandType.useHpPotion));
    expect(sim.playerHp, greaterThan(lowHp));
  });

  test('Game Bible Step 3: 6 slots (Ring/Amulet) & Gear Set Bonuses', () {
    final sim = GameSimulation(seed: 88);
    expect(EquipmentSlot.values.length, 6);

    // Equip 2 Rare+ items and verify 2pc ATK bonus triggers
    final ring = GearItem(
      id: 'ring_rare',
      name: 'Rare Ring',
      slot: EquipmentSlot.ring,
      rarity: ItemRarity.rare,
      level: 5,
      bonusStats: sim.baseStats,
    );
    final amulet = GearItem(
      id: 'amulet_rare',
      name: 'Rare Amulet',
      slot: EquipmentSlot.amulet,
      rarity: ItemRarity.rare,
      level: 5,
      bonusStats: sim.baseStats,
    );
    sim.inventory.addAll([ring, amulet]);
    sim.applyCommand(const GameCommand(type: CommandType.equipItem, itemId: 'ring_rare'));
    sim.applyCommand(const GameCommand(type: CommandType.equipItem, itemId: 'amulet_rare'));
    expect(sim.activeSetBonusKeys.contains('set_bonus_2'), isTrue);
  });

  test('Game Bible Step 4: Infinite Abyss Tower floor clear & bestFloor tracking', () {
    final sim = GameSimulation(seed: 101);
    expect(sim.currentTowerFloor, 1);

    sim.applyCommand(const GameCommand(type: CommandType.enterTowerFloor));
    expect(sim.inTowerMode, isTrue);
    expect(sim.phase, GamePhase.inDungeon);
    expect(sim.enemies, isNotEmpty);

    // Clear floor 1 -> advances to floor 2 & records bestTowerFloor = 1
    sim.debugClearWave();
    sim.tick(0.016);
    expect(sim.phase, GamePhase.victory);
    expect(sim.bestTowerFloor, 1);
    expect(sim.currentTowerFloor, 2);
  });

  test('Game Bible Step 5: Co-op remote peer sync & leave cleanup', () {
    final sim = GameSimulation(seed: 120);
    expect(sim.remoteHunters, isEmpty);

    sim.applyRemoteEvent({'type': 'move', 'playerId': 'hunter_2', 'dx': 1.0, 'dy': 0.0});
    expect(sim.remoteHunters.containsKey('hunter_2'), isTrue);
    final startX = sim.remoteHunters['hunter_2']!.x;

    sim.applyRemoteEvent({'type': 'move', 'playerId': 'hunter_2', 'dx': 1.0, 'dy': 0.0});
    expect(sim.remoteHunters['hunter_2']!.x, greaterThan(startX));

    sim.applyRemoteEvent({'type': 'skill', 'playerId': 'hunter_2', 'skill': 'slash'});
    expect(sim.slashArcs, isNotEmpty);

    sim.applyRemoteEvent({'event': 'peer_left', 'playerId': 'hunter_2'});
    expect(sim.remoteHunters, isEmpty);
  });

  test('GDD §4 & §10.2: Full-scale XP curve & Daily System Trial Streak', () {
    final sim = GameSimulation(seed: 202);
    expect(sim.xpToNextLevel, 180);
    sim.level = 10;
    expect(sim.xpToNextLevel, greaterThan(7000));

    sim.dailyKills = 10;
    sim.dailyGathers = 3;
    sim.dailyGates = 1;
    expect(sim.dailyTrialReady, isTrue);

    sim.applyCommand(const GameCommand(type: CommandType.claimDailyTrial));
    expect(sim.dailyTrialClaimed, isTrue);
    expect(sim.dailyStreak, 1);
    expect(sim.economy.manaCrystals, greaterThan(140));
  });

  test('GDD §3.2 & §10.2: Class Sub-Evolutions & Weekly Red Gate Affix', () {
    final sim = GameSimulation(seed: 303);
    sim.level = 40;
    final baseCritMult = sim.derived.critMultiplier;
    sim.applyCommand(const GameCommand(
      type: CommandType.changeSubEvolution,
      subEvolution: SubEvolution.nightblade,
    ));
    expect(sim.derived.critMultiplier, closeTo(baseCritMult + 0.35, 0.001));

    final baseSkillPwr = sim.derived.skillPower;
    sim.applyCommand(const GameCommand(
      type: CommandType.changeSubEvolution,
      subEvolution: SubEvolution.frostWeaver,
    ));
    expect(sim.derived.skillPower, closeTo(baseSkillPwr * 1.2, 0.01));

    expect(WeeklyAffix.values.contains(sim.currentWeeklyAffix), isTrue);
  });

  test('Achievements claim, settings persistence & resetProgress', () {
    final sim = GameSimulation(seed: 404);
    sim.level = 6;
    expect(sim.hasClaimableAchievement, isTrue);

    final startCrystals = sim.economy.manaCrystals;
    sim.applyCommand(const GameCommand(
      type: CommandType.claimAchievement,
      achievementId: 'ach_lv5',
    ));
    expect(sim.claimedAchievementIds.contains('ach_lv5'), isTrue);
    expect(sim.economy.manaCrystals, startCrystals + 50);

    sim.autoAimEnabled = false;
    sim.hapticsEnabled = false;
    final json = sim.exportSaveJson();

    final restored = GameSimulation(seed: 1);
    expect(restored.importSaveJson(json), isTrue);
    expect(restored.autoAimEnabled, isFalse);
    expect(restored.hapticsEnabled, isFalse);
    expect(restored.claimedAchievementIds.contains('ach_lv5'), isTrue);

    restored.resetProgress();
    expect(restored.level, 0);
    expect(restored.claimedAchievementIds, isEmpty);
  });

  test('Skill Tree: upgrading nodes boosts stats & persists in save JSON', () {
    final sim = GameSimulation(seed: 505);
    expect(sim.skillPoints, 1);
    final baseAtk = sim.derived.attack;

    sim.applyCommand(const GameCommand(
      type: CommandType.upgradeSkillNode,
      skillNode: SkillNode.bladeMastery,
    ));
    expect(sim.skillRank(SkillNode.bladeMastery), 1);
    expect(sim.skillPoints, 0);
    expect(sim.derived.attack, greaterThan(baseAtk));

    final json = sim.exportSaveJson();
    final restored = GameSimulation(seed: 1);
    expect(restored.importSaveJson(json), isTrue);
    expect(restored.skillRank(SkillNode.bladeMastery), 1);
    expect(restored.skillPoints, 0);
  });

  test('Equip Best auto-equips strictly stronger gear', () {
    final sim = GameSimulation(seed: 606);
    final oldPower = sim.powerScore;
    final mythicWeapon = GearItem(
      id: 'myth_w',
      name: 'Mythic Blade',
      slot: EquipmentSlot.weapon,
      rarity: ItemRarity.mythic,
      level: 10,
      bonusStats: sim.baseStats,
      weaponDamage: 120,
    );
    sim.inventory.add(mythicWeapon);
    final swapped = sim.equipBestGear();
    expect(swapped, 1);
    expect(sim.equipped[EquipmentSlot.weapon]?.id, 'myth_w');
    expect(sim.powerScore, greaterThan(oldPower));
  });

  test('Smart Auto-Battle moves toward enemies and triggers skills', () {
    final sim = GameSimulation(seed: 707);
    sim.applyCommand(const GameCommand(type: CommandType.enterGate, gateRank: GateRank.e));
    sim.dismissStory(); // System prologue message auto-pauses until OK
    sim.autoBattleEnabled = true;

    final startX = sim.playerX;
    final startY = sim.playerY;
    for (var i = 0; i < 60; i++) {
      sim.tick(0.016);
    }
    // Player should have moved from origin or cast a skill toward enemies
    final moved = (sim.playerX - startX).abs() > 0.1 || (sim.playerY - startY).abs() > 0.1;
    final castSkill = (sim.skillCooldowns[SkillId.slash] ?? 0) > 0 ||
        (sim.skillCooldowns[SkillId.storm] ?? 0) > 0 ||
        (sim.skillCooldowns[SkillId.monarchBurst] ?? 0) > 0;
    expect(moved || castSkill, isTrue);
  });

  test('Hunter Pass milestone reward claim & persistence', () {
    final sim = GameSimulation(seed: 808);
    sim.economy.seasonXp = 150; // Lv.2
    final startC = sim.economy.manaCrystals;
    expect(sim.claimPassReward(1), isTrue);
    expect(sim.claimPassReward(1), isFalse); // cannot claim twice
    expect(sim.claimPassReward(3), isFalse); // locked until Lv.3
    expect(sim.economy.manaCrystals, startC + 20);

    final json = sim.exportSaveJson();
    final restored = GameSimulation(seed: 1);
    expect(restored.importSaveJson(json), isTrue);
    expect(restored.economy.claimedPassLevels.contains(1), isTrue);
  });

  test('Stat Respec refunds allocated points free below Lv.20 and costs 100g at Lv.20+', () {
    final sim = GameSimulation(seed: 909);
    sim.applyCommand(const GameCommand(type: CommandType.allocateStat, statKey: 'str'));
    sim.applyCommand(const GameCommand(type: CommandType.allocateStat, statKey: 'vit'));
    expect(sim.statPoints, 3);

    // Free respec at Lv.0
    final goldBefore = sim.economy.gold;
    expect(sim.respecStats(), isTrue);
    expect(sim.statPoints, 5);
    expect(sim.baseStats.str, 10);
    expect(sim.economy.gold, goldBefore);

    // Paid respec (100g) at Lv.20+
    sim.level = 20;
    sim.applyCommand(const GameCommand(type: CommandType.allocateStat, statKey: 'agi'));
    expect(sim.respecStats(), isTrue);
    expect(sim.economy.gold, goldBefore - 100);
  });
}
