enum AchievementMetric {
  level,
  totalGates,
  enemiesSlain,
  shadowsExtracted,
  bestTowerFloor,
  dailyStreak,
  itemsCrafted,
}

class AchievementDef {
  const AchievementDef({
    required this.id,
    required this.metric,
    required this.target,
    required this.rewardCrystals,
    required this.rewardShards,
    this.titleEn,
    this.titleAr,
    this.bodyEn,
    this.bodyAr,
  });

  final String id;
  final AchievementMetric metric;
  final int target;
  final int rewardCrystals;
  final int rewardShards;
  final String? titleEn;
  final String? titleAr;
  final String? bodyEn;
  final String? bodyAr;

  static const List<AchievementDef> catalog = [
    AchievementDef(
      id: 'ach_lv5',
      metric: AchievementMetric.level,
      target: 5,
      rewardCrystals: 50,
      rewardShards: 10,
    ),
    AchievementDef(
      id: 'ach_slay25',
      metric: AchievementMetric.enemiesSlain,
      target: 25,
      rewardCrystals: 40,
      rewardShards: 8,
    ),
    AchievementDef(
      id: 'ach_gates5',
      metric: AchievementMetric.totalGates,
      target: 5,
      rewardCrystals: 80,
      rewardShards: 15,
    ),
    AchievementDef(
      id: 'ach_shadows3',
      metric: AchievementMetric.shadowsExtracted,
      target: 3,
      rewardCrystals: 90,
      rewardShards: 18,
    ),
    AchievementDef(
      id: 'ach_craft3',
      metric: AchievementMetric.itemsCrafted,
      target: 3,
      rewardCrystals: 60,
      rewardShards: 12,
    ),
    AchievementDef(
      id: 'ach_tower5',
      metric: AchievementMetric.bestTowerFloor,
      target: 5,
      rewardCrystals: 120,
      rewardShards: 25,
    ),
    AchievementDef(
      id: 'ach_streak3',
      metric: AchievementMetric.dailyStreak,
      target: 3,
      rewardCrystals: 100,
      rewardShards: 20,
    ),
  ];
}
