import 'dart:math';

import 'enums.dart';
import 'stats.dart';

class GearItem {
  const GearItem({
    required this.id,
    required this.name,
    required this.slot,
    required this.rarity,
    required this.level,
    required this.bonusStats,
    this.weaponDamage = 0,
    this.armorDefense = 0,
    this.enhanceLevel = 0,
    this.isCosmeticSpecial = false,
  });

  final String id;
  final String name;
  final EquipmentSlot slot;
  final ItemRarity rarity;
  final int level;
  final HunterStats bonusStats;
  final double weaponDamage;
  final double armorDefense;
  final int enhanceLevel;
  final bool isCosmeticSpecial;

  double get effectiveDamage => weaponDamage * (1 + enhanceLevel * 0.14);
  double get effectiveDefense => armorDefense * (1 + enhanceLevel * 0.12);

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

  int get salvageGold => (15 + level * 8) * (rarity.index + 1);
  int get salvageShards => max(1, rarity.index + 1);

  GearItem enhanced() => GearItem(
        id: id,
        name: name,
        slot: slot,
        rarity: rarity,
        level: level,
        bonusStats: bonusStats,
        weaponDamage: weaponDamage,
        armorDefense: armorDefense,
        enhanceLevel: enhanceLevel + 1,
        isCosmeticSpecial: isCosmeticSpecial,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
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
        'isCosmeticSpecial': isCosmeticSpecial,
      };

  factory GearItem.fromJson(Map<String, dynamic> json) => GearItem(
        id: json['id'] as String,
        name: json['name'] as String,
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

    return GearItem(
      id: 'item_${serial}_${rng.nextInt(99999)}',
      name: '${rarity.label} $baseName',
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
      isCosmeticSpecial: rarity.index >= ItemRarity.legendary.index,
    );
  }
}
