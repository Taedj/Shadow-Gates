enum GateRank {
  e('E', 'Goblin Gate', 1.0, 0xFF6B7280),
  d('D', 'Spider Cavern', 1.45, 0xFF22C55E),
  c('C', 'Lizardman Swamp', 2.0, 0xFF3B82F6),
  b('B', 'Ice Elf Tundra', 2.8, 0xFF06B6D4),
  a('A', 'Demon Castle', 4.0, 0xFFA855F7),
  s('S', 'Shadow Citadel', 6.0, 0xFFF59E0B),
  red('RED', 'Red Gate: Abyss', 8.5, 0xFFEF4444);

  const GateRank(this.label, this.title, this.difficulty, this.colorHex);

  final String label;
  final String title;
  final double difficulty;
  final int colorHex;

  int get recommendedLevel {
    switch (this) {
      case GateRank.e:
        return 1;
      case GateRank.d:
        return 4;
      case GateRank.c:
        return 8;
      case GateRank.b:
        return 14;
      case GateRank.a:
        return 22;
      case GateRank.s:
        return 32;
      case GateRank.red:
        return 40;
    }
  }

  int get keyCost => this == GateRank.e ? 0 : 1;
  bool get isSpecial => this == GateRank.red || this == GateRank.s;
}

enum ItemRarity {
  common('Common', 0xFF9CA3AF, 1.0),
  uncommon('Uncommon', 0xFF22C55E, 1.35),
  rare('Rare', 0xFF3B82F6, 1.8),
  epic('Epic', 0xFFA855F7, 2.5),
  legendary('Legendary', 0xFFF59E0B, 3.6),
  mythic('Mythic', 0xFFEF4444, 5.2);

  const ItemRarity(this.label, this.colorHex, this.multiplier);

  final String label;
  final int colorHex;
  final double multiplier;
}

enum EquipmentSlot {
  weapon('Weapon'),
  armor('Armor'),
  cloak('Cloak'),
  relic('Relic'),
  ring('Ring'),
  amulet('Amulet');

  const EquipmentSlot(this.label);
  final String label;
}

enum HunterClass {
  novice('E-Rank Hunter', 'Balanced survivor learning the System'),
  assassin('Shadow Assassin', 'High AGI & crit damage, lethal dashes'),
  battlemage('Arcane Breaker', 'High INT & shockwave skill power'),
  monarch('Shadow Monarch', 'Commands a larger, stronger shadow army');

  const HunterClass(this.label, this.description);
  final String label;
  final String description;
}

enum SubEvolution {
  none,
  nightblade,     // Assassin: +35% Crit Dmg
  venomDancer,    // Assassin: +15% Attack Speed (lower slash CD)
  frostWeaver,    // Battlemage: +20% Skill Power
  abyssPyro,      // Battlemage: +25% Domain AoE dmg
  legionCommander,// Monarch: Shadows +30% damage
  soulReaper,     // Monarch: Heal 10% HP on ARISE
}

enum WeeklyAffix {
  bloodMoon,   // +30% enemy speed, +50% Shard drops
  manaSurge,   // -40% skill cooldowns
  ironHorde,   // +25% enemy HP, +50% Silver & Gold
}

enum SkillNode {
  bladeMastery,    // +8% ATK per rank
  shadowSwiftness, // +5% Move Speed & -5% Dash CD per rank
  ironVitality,    // +10% Max HP per rank
  arcaneSurge,     // +10% Skill Power per rank
  monarchWill,     // +1 Max Shadow per rank
  fortuneEye,      // +10% Drop Bonus & +15% Silver/Gold per rank
}

enum SkillId {
  slash('Ruler Slash', 0.45, 0),
  dash('Shadow Step', 1.6, 12),
  storm('Dagger Storm', 4.5, 25),
  monarchBurst('Monarch Domain', 9.0, 42);

  const SkillId(this.label, this.cooldown, this.manaCost);
  final String label;
  final double cooldown;
  final int manaCost;
}

enum EnemyKind {
  goblin('Goblin Stalker', false, 58, 11, 2.45, 0xFF4ADE80),
  archer('Ash Archer', false, 48, 14, 2.1, 0xFFFB923C),
  brute('Iron Brute', false, 125, 20, 1.75, 0xFF94A3B8),
  frostElf('Frost Lancer', false, 145, 24, 2.55, 0xFF38BDF8),
  boss('Gate Sovereign', true, 480, 34, 2.05, 0xFFDC2626);

  const EnemyKind(
    this.label,
    this.isBoss,
    this.baseHp,
    this.baseDamage,
    this.baseSpeed,
    this.colorHex,
  );

  final String label;
  final bool isBoss;
  final double baseHp;
  final double baseDamage;
  final double baseSpeed;
  final int colorHex;
}

enum AuraSkin {
  none('Default Cyan', 0, 0xFF38BDF8, false),
  violetMonarch('Violet Monarch', 120, 0xFFA855F7, false),
  crimsonEclipse('Crimson Eclipse', 240, 0xFFEF4444, false),
  solarAscendant('Solar Ascendant', 400, 0xFFFACC15, true);

  const AuraSkin(this.label, this.crystalCost, this.colorHex, this.isPrestige);
  final String label;
  final int crystalCost;
  final int colorHex;
  final bool isPrestige;
}

enum GamePhase {
  hub,
  inDungeon,
  victory,
  defeat,
}
