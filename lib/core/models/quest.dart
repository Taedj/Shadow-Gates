import 'enums.dart';

enum ResourceKind {
  scrapIron,
  manaHerb,
  venomGland,
  frostCrystal,
  demonEmber,
  abyssHeart,
}

enum QuestMetric {
  gatherNodes,
  slayEnemies,
  clearGates,
  spendStats,
  extractShadows,
  craftGear,
  clearDCGate,
  clearRedGate,
  clearGateRank,
  clearCamp,
  reportDungeon,
}

class QuestDef {
  const QuestDef({
    required this.id,
    required this.code,
    required this.metric,
    required this.target,
    required this.rewardSilver,
    required this.rewardGold,
    required this.rewardCrystals,
    required this.rewardKeys,
    required this.rewardXp,
    this.rewardShards = 0,
    this.titleEn,
    this.titleAr,
    this.objectiveEn,
    this.objectiveAr,
    this.messageId,
    this.requiresQuest,
    this.choiceGroup,
    this.revealGate,
    this.gateRank,
    this.campId,
  });

  final String id;
  final String code;
  final QuestMetric metric;
  final int target;
  final int rewardSilver;
  final int rewardGold;
  final int rewardCrystals;
  final int rewardKeys;
  final int rewardXp;
  final int rewardShards;
  final String? titleEn;
  final String? titleAr;
  final String? objectiveEn;
  final String? objectiveAr;
  final String? messageId;
  final String? requiresQuest;
  final String? choiceGroup;
  final String? revealGate;
  final GateRank? gateRank;
  final String? campId;

  /// Ordered easiest -> hardest matching the Master Game Bible (Book II).
  static const List<QuestDef> catalog = [
    QuestDef(
      id: 'q0_gather',
      code: 'Q0.1',
      metric: QuestMetric.gatherNodes,
      target: 2,
      rewardSilver: 60,
      rewardGold: 20,
      rewardCrystals: 15,
      rewardKeys: 1,
      rewardXp: 45,
    ),
    QuestDef(
      id: 'q0_slay',
      code: 'Q0.2',
      metric: QuestMetric.slayEnemies,
      target: 5,
      rewardSilver: 90,
      rewardGold: 30,
      rewardCrystals: 20,
      rewardKeys: 1,
      rewardXp: 65,
    ),
    QuestDef(
      id: 'q1_clear_e',
      code: 'Q1.1',
      metric: QuestMetric.clearGates,
      target: 1,
      rewardSilver: 150,
      rewardGold: 60,
      rewardCrystals: 30,
      rewardKeys: 2,
      rewardXp: 90,
    ),
    QuestDef(
      id: 'q1_stats',
      code: 'Q1.2',
      metric: QuestMetric.spendStats,
      target: 3,
      rewardSilver: 120,
      rewardGold: 45,
      rewardCrystals: 25,
      rewardKeys: 1,
      rewardXp: 70,
    ),
    QuestDef(
      id: 'q1_arise',
      code: 'Q1.3',
      metric: QuestMetric.extractShadows,
      target: 1,
      rewardSilver: 200,
      rewardGold: 80,
      rewardCrystals: 45,
      rewardKeys: 2,
      rewardXp: 120,
    ),
    QuestDef(
      id: 'q2_craft',
      code: 'Q2.1',
      metric: QuestMetric.craftGear,
      target: 1,
      rewardSilver: 260,
      rewardGold: 120,
      rewardCrystals: 50,
      rewardKeys: 2,
      rewardXp: 150,
    ),
    QuestDef(
      id: 'q2_dc_gate',
      code: 'Q2.2',
      metric: QuestMetric.clearDCGate,
      target: 1,
      rewardSilver: 350,
      rewardGold: 160,
      rewardCrystals: 70,
      rewardKeys: 3,
      rewardXp: 210,
    ),
    QuestDef(
      id: 'q3_red_gate',
      code: 'Q3.1',
      metric: QuestMetric.clearRedGate,
      target: 1,
      rewardSilver: 700,
      rewardGold: 350,
      rewardCrystals: 150,
      rewardKeys: 4,
      rewardXp: 360,
    ),
  ];
}
