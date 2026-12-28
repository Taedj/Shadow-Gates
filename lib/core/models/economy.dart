import 'enums.dart';
import 'game_catalog.dart';
import 'quest.dart';

/// Fair F2P + Smart Monetization ledger.
/// Core rule: spending accelerates access/convenience and unlocks prestige cosmetics,
/// while EVERY power-tier item can be earned free via Gate clears, Shards, and Pity.
class EconomyState {
  int silver = 0; // Primary starter currency earned from mobs, gathering & quests
  int gold = 180;
  int manaCrystals = 140; // Earnable in-game from bosses/daily quests + optional IAP
  int gateKeys = 5;
  int shadowShards = 12; // Crafting & enhancement currency from salvaging
  int hpPotions = 2;
  int mpPotions = 2;
  final Map<ResourceKind, int> materials = {
    for (final k in ResourceKind.values) k: 0,
  };
  int pityCounter = 0; // Guaranteed Epic+ every 10 summons, Legendary/Mythic via grind
  static const int epicPityThreshold = 10;
  static const int summonCostCrystals = 60;
  static const int keyPackCostCrystals = 40;
  bool dailyClaimed = false;
  int seasonXp = 0;
  int totalGatesCleared = 0;
  int redGatesCleared = 0;
  final Map<String, int> gateClears = {
    for (final r in GateRank.values) r.name: 0,
  };
  final Map<String, int> rankDropPity = {
    for (final r in GateRank.values) r.name: 0,
  };
  final Map<String, int> enhancePity = {
    for (final s in EquipmentSlot.values) s.name: 0,
  };

  static int pityThresholdFor(GateRank rank) => switch (rank) {
    GateRank.e || GateRank.d => 12,
    GateRank.c || GateRank.b => 25,
    GateRank.a || GateRank.s => 40,
    GateRank.red => 60,
  };

  static ItemRarity pityMinRarityFor(GateRank rank) => switch (rank) {
    GateRank.e || GateRank.d => ItemRarity.rare,
    GateRank.c || GateRank.b => ItemRarity.epic,
    GateRank.a || GateRank.s => ItemRarity.legendary,
    GateRank.red => ItemRarity.mythic,
  };

  final Set<AuraSkin> unlockedAuras = {AuraSkin.none};
  AuraSkin equippedAura = AuraSkin.none;
  final Set<int> claimedPassLevels = {};

  static const Map<int, ({int crystals, int shards, int keys})> passRewards = {
    1: (crystals: 20, shards: 4, keys: 1),
    2: (crystals: 35, shards: 8, keys: 1),
    3: (crystals: 50, shards: 12, keys: 2),
    4: (crystals: 75, shards: 18, keys: 2),
    5: (crystals: 120, shards: 25, keys: 3),
  };

  int get seasonLevel => 1 + (seasonXp ~/ 120);
  double get seasonProgress => (seasonXp % 120) / 120.0;

  /// Published drop odds for transparency and fair play (P-A rebalanced).
  /// `E` and `D` gates have 0.00% Mythic chance so each rarity has its chapter.
  static Map<ItemRarity, double> dungeonDropOdds(GateRank rank) {
    final override = GameCatalog.active?.dropOdds[rank];
    if (override != null) return override;
    switch (rank) {
      case GateRank.e:
        return {
          ItemRarity.common: 0.68,
          ItemRarity.uncommon: 0.26,
          ItemRarity.rare: 0.055,
          ItemRarity.epic: 0.0048,
          ItemRarity.legendary: 0.0002,
          ItemRarity.mythic: 0.0,
        };
      case GateRank.d:
        return {
          ItemRarity.common: 0.54,
          ItemRarity.uncommon: 0.32,
          ItemRarity.rare: 0.12,
          ItemRarity.epic: 0.019,
          ItemRarity.legendary: 0.001,
          ItemRarity.mythic: 0.0,
        };
      case GateRank.c:
        return {
          ItemRarity.common: 0.38,
          ItemRarity.uncommon: 0.36,
          ItemRarity.rare: 0.20,
          ItemRarity.epic: 0.054,
          ItemRarity.legendary: 0.0055,
          ItemRarity.mythic: 0.0005,
        };
      case GateRank.b:
        return {
          ItemRarity.common: 0.24,
          ItemRarity.uncommon: 0.32,
          ItemRarity.rare: 0.29,
          ItemRarity.epic: 0.125,
          ItemRarity.legendary: 0.023,
          ItemRarity.mythic: 0.002,
        };
      case GateRank.a:
        return {
          ItemRarity.common: 0.14,
          ItemRarity.uncommon: 0.24,
          ItemRarity.rare: 0.32,
          ItemRarity.epic: 0.225,
          ItemRarity.legendary: 0.068,
          ItemRarity.mythic: 0.007,
        };
      case GateRank.s:
        return {
          ItemRarity.common: 0.06,
          ItemRarity.uncommon: 0.14,
          ItemRarity.rare: 0.28,
          ItemRarity.epic: 0.32,
          ItemRarity.legendary: 0.17,
          ItemRarity.mythic: 0.03,
        };
      case GateRank.red:
        return {
          ItemRarity.common: 0.0,
          ItemRarity.uncommon: 0.08,
          ItemRarity.rare: 0.20,
          ItemRarity.epic: 0.36,
          ItemRarity.legendary: 0.27,
          ItemRarity.mythic: 0.09,
        };
    }
  }
}
