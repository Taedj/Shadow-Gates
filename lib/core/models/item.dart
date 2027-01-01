import 'dart:math';

import '../i18n/app_locale.dart';
import 'enums.dart';
import 'game_catalog.dart';
import 'stats.dart';

class GearItem {
  static const int maxEnhanceLevel = 30;

  const GearItem({
    required this.id,
    required this.name,
    this.designId,
    this.forgeCost,
    required this.slot,
    required this.rarity,
    required this.level,
    required this.bonusStats,
    this.weaponDamage = 0,
    this.armorDefense = 0,
    this.enhanceLevel = 0,
    this.qualityPct = 100,
    this.isCosmeticSpecial = false,
  });

  final String id;
  final String name;
  final String? designId;
  // Keep the actual price across equipment changes and catalog rollbacks.
  final ({int gold, int shards})? forgeCost;

  GearDesign? get design {
    final value = GameCatalog.active?.gear[designId];
    return value != null && value.slot == slot && value.rarity == rarity ? value : null;
  }

  String get displayName {
    if (designId != null) return design?.name.localized(AppLocale.isAr) ?? name;
    return AppLocale.itemDisplayName(slotName: slot.name, rarityName: rarity.name, fallback: name);
  }

  final EquipmentSlot slot;
  final ItemRarity rarity;
  final int level;
  final HunterStats bonusStats;
  final double weaponDamage;
  final double armorDefense;
  final int enhanceLevel;
  final int qualityPct;
  final bool isCosmeticSpecial;

  /// Enhancement power curve: +4.5% per level plus +10% milestones at +10/+20/+30.
  static double enhanceMultiplier(int lv) {
    final clamped = lv.clamp(0, maxEnhanceLevel);
    final milestones = clamped ~/ 10;
    return 1.0 + clamped * 0.045 + milestones * 0.10;
  }

  static int enhanceGoldCost(int currentLevel) =>
      (65 * pow(1.24, currentLevel)).round();

  static int enhanceShardCost(int currentLevel) =>
      (3 * pow(1.22, currentLevel)).round();

  /// Base success probability for enhancing from [currentLevel] -> +1.
  static double enhanceBaseChance(int currentLevel) {
    final next = currentLevel + 1;
    if (next <= 5) return 1.0;
    if (next <= 10) return 0.85;
    if (next <= 15) return 0.65;
    if (next <= 20) return 0.45;
    if (next <= 25) return 0.28;
    return 0.15;
  }

  double get _qualityMult => qualityPct / 100.0;
  double get effectiveDamage =>
      weaponDamage * _qualityMult * enhanceMultiplier(enhanceLevel);
  double get effectiveDefense =>
      armorDefense * _qualityMult * enhanceMultiplier(enhanceLevel);

  String get qualityTier {
    if (qualityPct >= 115) return 'masterwork';
    if (qualityPct >= 105) return 'superior';
    if (qualityPct >= 95) return 'standard';
    return 'worn';
  }

  int get powerScore {
    final statTotal = bonusStats.str +
        bonusStats.agi +
        bonusStats.vit +
        bonusStats.intl +
        bonusStats.per;
    return (statTotal * 8 +
            effectiveDamage * 5 +
            effectiveDefense * 6 +
            rarity.index * 35)
        .round();
  }

  static ({int gold, int shards})? readForgeCost(Object? raw) {
    if (raw == null) return null;
    if (raw case {'gold': int gold, 'shards': int shards}) {
      if (gold >= 0 && gold <= 100000000 && shards >= 0 && shards <= 1000000) {
        return (gold: gold, shards: shards);
      }
    }
    throw const FormatException('Invalid item forge cost.');
  }

  // Each paid ingredient must have a net cost, even on discounted recipes.
  int _salvageYield(int normal, int? paid) =>
      paid == null ? normal : min(normal, max(0, paid - 1));

  int get salvageGold =>
      _salvageYield((15 + level * 8) * (rarity.index + 1), forgeCost?.gold);
  int get salvageShards => _salvageYield(rarity.index + 1, forgeCost?.shards);

  GearItem enhanced() => GearItem(
        id: id,
        name: name,
        designId: designId,
        forgeCost: forgeCost,
        slot: slot,
        rarity: rarity,
        level: level,
        bonusStats: bonusStats,
        weaponDamage: weaponDamage,
        armorDefense: armorDefense,
        enhanceLevel: min(maxEnhanceLevel, enhanceLevel + 1),
        qualityPct: qualityPct,
        isCosmeticSpecial: isCosmeticSpecial,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (designId != null) 'designId': designId,
        if (forgeCost case final cost?)
          'forgeCost': {'gold': cost.gold, 'shards': cost.shards},
        'slot': slot.name,
        'rarity': rarity.name,
        'level': level,
        'str': bonusStats.str,
        'agi': bonusStats.agi,
        'vit': bonusStats.vit,
        'intl': bonusStats.intl,
        'per': bonusStats.per,
        'weaponDamage': weaponDamage,
        'armorDefense': armorDefense,
        'enhanceLevel': enhanceLevel,
        'qualityPct': qualityPct,
        'isCosmeticSpecial': isCosmeticSpecial,
      };

  factory GearItem.fromJson(Map<String, dynamic> json) => GearItem(
        id: json['id'] as String,
        name: json['name'] as String,
        designId: json['designId'] as String?,
        forgeCost: readForgeCost(json['forgeCost']),
        slot: EquipmentSlot.values.byName(json['slot'] as String),
        rarity: ItemRarity.values.byName(json['rarity'] as String),
        level: json['level'] as int,
        bonusStats: HunterStats(
          str: json['str'] as int? ?? 0,
          agi: json['agi'] as int? ?? 0,
          vit: json['vit'] as int? ?? 0,
          intl: json['intl'] as int? ?? 0,
          per: json['per'] as int? ?? 0,
        ),
        weaponDamage: (json['weaponDamage'] as num?)?.toDouble() ?? 0,
        armorDefense: (json['armorDefense'] as num?)?.toDouble() ?? 0,
        enhanceLevel: json['enhanceLevel'] as int? ?? 0,
        qualityPct: (json['qualityPct'] as int? ?? 100).clamp(80, 120),
        isCosmeticSpecial: json['isCosmeticSpecial'] as bool? ?? false,
      );

  static const _weaponNames = [
    'Rasaka Fang',
    'Knight Killer',
    'Shadow Edge',
    'Kasaka Venom',
    'Demon King Dagger',
    'Monarch Twinblade',
  ];
  static const _armorNames = [
    'Hunter Coat',
    'Shadow Plate',
    'Warden Cuirass',
    'Obsidian Mail',
    'Abyssal Mantle',
    'Sovereign Harness',
  ];
  static const _cloakNames = [
    'Tattered Cape',
    'Mist Shroud',
    'Umbral Drape',
    'Nightfall Cloak',
    'Eclipse Mantle',
    'Monarch Cape',
  ];
  static const _relicNames = [
    'Runestone',
    'Gate Shard',
    'Blood Ring',
    'Soul Lantern',
    'Void Heart',
    'Sovereign Seal',
  ];
  static const _ringNames = [
    'Iron Band',
    'Mana Loop',
    'Shadow Ring',
    'Frost Signet',
    'Demon Band',
    'Monarch Ring',
  ];
  static const _amuletNames = [
    'Stone Charm',
    'Hunter Pendant',
    'Umbral Choker',
    'Glacier Talisman',
    'Abyssal Locket',
    'Sovereign Heart',
  ];

  static GearItem generate({
    required Random rng,
    required int level,
    required ItemRarity rarity,
    EquipmentSlot? forcedSlot,
    int? forcedQualityPct,
    String? designId,
    String? designName,
    ({int gold, int shards})? forgeCost,
    required int serial,
  }) {
    final slot = forcedSlot ??
        EquipmentSlot.values[rng.nextInt(EquipmentSlot.values.length)];
    final mult = rarity.multiplier * (1 + level * 0.08);
    final names = switch (slot) {
      EquipmentSlot.weapon => _weaponNames,
      EquipmentSlot.armor => _armorNames,
      EquipmentSlot.cloak => _cloakNames,
      EquipmentSlot.relic => _relicNames,
      EquipmentSlot.ring => _ringNames,
      EquipmentSlot.amulet => _amuletNames,
    };
    final baseName = names[min(names.length - 1, rarity.index)];

    int roll(double scale) => max(0, (rng.nextDouble() * scale * mult).round());

    // Roll item Quality % (80–120%): Worn 45%, Standard 38%, Superior 14%, Masterwork 3%.
    final qRoll = rng.nextDouble();
    final qualityPct = qRoll < 0.45
        ? 80 + rng.nextInt(15)
        : (qRoll < 0.83
              ? 95 + rng.nextInt(10)
              : (qRoll < 0.97
                    ? 105 + rng.nextInt(10)
                    : 115 + rng.nextInt(6)));

    return GearItem(
      id: 'item_${serial}_${rng.nextInt(99999)}',
      designId: designId,
      forgeCost: forgeCost,
      name: designName ?? '${rarity.label} $baseName',
      slot: slot,
      rarity: rarity,
      level: level,
      bonusStats: HunterStats(
        str: slot == EquipmentSlot.weapon ? 2 + roll(3.2) : roll(1.6),
        agi: (slot == EquipmentSlot.cloak || slot == EquipmentSlot.ring) ? 2 + roll(3.0) : roll(1.6),
        vit: slot == EquipmentSlot.armor ? 2 + roll(3.2) : roll(1.6),
        intl: (slot == EquipmentSlot.relic || slot == EquipmentSlot.amulet) ? 2 + roll(3.2) : roll(1.6),
        per: roll(2.1),
      ),
      weaponDamage: slot == EquipmentSlot.weapon ? 8 * mult : 0,
      armorDefense: slot == EquipmentSlot.armor ? 4.5 * mult : 0,
      qualityPct: forcedQualityPct ?? qualityPct,
      isCosmeticSpecial: rarity.index >= ItemRarity.legendary.index,
    );
  }
}
