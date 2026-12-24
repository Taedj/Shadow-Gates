import 'enums.dart';

class HunterStats {
  const HunterStats({
    this.str = 10,
    this.agi = 10,
    this.vit = 10,
    this.intl = 10,
    this.per = 10,
  });

  final int str;
  final int agi;
  final int vit;
  final int intl;
  final int per;

  HunterStats copyWith({
    int? str,
    int? agi,
    int? vit,
    int? intl,
    int? per,
  }) {
    return HunterStats(
      str: str ?? this.str,
      agi: agi ?? this.agi,
      vit: vit ?? this.vit,
      intl: intl ?? this.intl,
      per: per ?? this.per,
    );
  }

  HunterStats add(HunterStats other) {
    return HunterStats(
      str: str + other.str,
      agi: agi + other.agi,
      vit: vit + other.vit,
      intl: intl + other.intl,
      per: per + other.per,
    );
  }

  Map<String, dynamic> toJson() => {
        'str': str,
        'agi': agi,
        'vit': vit,
        'intl': intl,
        'per': per,
      };
}

class DerivedStats {
  const DerivedStats({
    required this.maxHp,
    required this.maxMp,
    required this.attack,
    required this.skillPower,
    required this.defense,
    required this.moveSpeed,
    required this.critChance,
    required this.critMultiplier,
    required this.dropBonus,
    required this.maxShadows,
  });

  final double maxHp;
  final double maxMp;
  final double attack;
  final double skillPower;
  final double defense;
  final double moveSpeed;
  final double critChance;
  final double critMultiplier;
  final double dropBonus;
  final int maxShadows;

  factory DerivedStats.compute({
    required HunterStats base,
    required HunterStats gear,
    required int level,
    required HunterClass hunterClass,
    required double weaponDamage,
    required double armorDefense,
  }) {
    final s = base.add(gear);
    final classCrit = hunterClass == HunterClass.assassin ? 0.12 : 0.0;
    final classSkill = hunterClass == HunterClass.battlemage ? 1.3 : 1.0;
    final classShadows = hunterClass == HunterClass.monarch ? 2 : 0;

    return DerivedStats(
      maxHp: 110 + (level * 18) + (s.vit * 14),
      maxMp: 60 + (level * 8) + (s.intl * 6),
      attack: 12 + (s.str * 2.4) + (level * 2.0) + weaponDamage,
      skillPower: (24 + (s.intl * 3.6) + (s.str * 1.1) + weaponDamage * 0.8) * classSkill,
      defense: 4 + (s.vit * 0.9) + armorDefense,
      moveSpeed: (4.4 + (s.agi * 0.065)).clamp(4.4, 7.6),
      critChance: (0.08 + (s.agi * 0.005) + (s.per * 0.004) + classCrit).clamp(0.05, 0.72),
      critMultiplier: 1.55 + (s.per * 0.025),
      dropBonus: (s.per * 0.015).clamp(0.0, 0.75),
      maxShadows: (2 + (s.intl ~/ 8) + classShadows).clamp(2, 8),
    );
  }
}
