import 'enums.dart';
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

  /// Published drop odds for transparency and fair play.
  static Map<ItemRarity, double> dungeonDropOdds(GateRank rank) {
    switch (rank) {
      case GateRank.e:
        return {
          ItemRarity.common: 0.55,
          ItemRarity.uncommon: 0.30,
          ItemRarity.rare: 0.12,
          ItemRarity.epic: 0.025,
          ItemRarity.legendary: 0.0045,
          ItemRarity.mythic: 0.0005,
        };
      case GateRank.d:
        return {
          ItemRarity.common: 0.42,
          ItemRarity.uncommon: 0.34,
          ItemRarity.rare: 0.18,
          ItemRarity.epic: 0.048,
          ItemRarity.legendary: 0.010,
          ItemRarity.mythic: 0.002,
        };
      case GateRank.c:
        return {
          ItemRarity.common: 0.28,
          ItemRarity.uncommon: 0.34,
          ItemRarity.rare: 0.26,
          ItemRarity.epic: 0.09,
          ItemRarity.legendary: 0.025,
          ItemRarity.mythic: 0.005,
        };
      case GateRank.b:
        return {
          ItemRarity.common: 0.18,
          ItemRarity.uncommon: 0.28,
          ItemRarity.rare: 0.32,
          ItemRarity.epic: 0.16,
          ItemRarity.legendary: 0.05,
          ItemRarity.mythic: 0.01,
        };
      case GateRank.a:
        return {
          ItemRarity.common: 0.10,
          ItemRarity.uncommon: 0.22,
          ItemRarity.rare: 0.32,
          ItemRarity.epic: 0.24,
          ItemRarity.legendary: 0.095,
          ItemRarity.mythic: 0.025,
        };
      case GateRank.s:
        return {
          ItemRarity.common: 0.05,
          ItemRarity.uncommon: 0.15,
          ItemRarity.rare: 0.30,
          ItemRarity.epic: 0.30,
          ItemRarity.legendary: 0.15,
          ItemRarity.mythic: 0.05,
        };
      case GateRank.red:
        return {
          ItemRarity.common: 0.0,
          ItemRarity.uncommon: 0.10,
          ItemRarity.rare: 0.25,
          ItemRarity.epic: 0.35,
          ItemRarity.legendary: 0.21,
          ItemRarity.mythic: 0.09,
        };
    }
  }
}
