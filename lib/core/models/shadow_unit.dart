import 'enums.dart';

enum ShadowTier {
  soldier(1, 0, 0, 1.0, 0xFF8B5CF6),
  knight(2, 35, 0, 1.4, 0xFFA855F7),
  eliteKnight(3, 120, 0, 1.85, 0xFF38BDF8),
  commander(4, 350, 5, 2.5, 0xFFFACC15);

  const ShadowTier(
    this.level,
    this.shardCost,
    this.abyssHeartCost,
    this.statMultiplier,
    this.auraColorHex,
  );

  final int level;
  final int shardCost;
  final int abyssHeartCost;
  final double statMultiplier;
  final int auraColorHex;

  ShadowTier? get next {
    if (index + 1 < ShadowTier.values.length) {
      return ShadowTier.values[index + 1];
    }
    return null;
  }
}

enum ShadowRole { skirmisher, ranger, tank, assassin, support, mage, sovereign }

enum ShadowFormation { balanced, guard, hunt }

class ShadowArchetype {
  const ShadowArchetype({
    required this.role,
    required this.baseHp,
    required this.baseDmg,
    required this.attackCooldown,
    required this.moveSpeed,
    required this.defensePct,
    required this.attackRange,
    required this.tauntDuration,
    required this.namesEn,
    required this.namesAr,
  });

  final ShadowRole role;
  final double baseHp;
  final double baseDmg;
  final double attackCooldown;
  final double moveSpeed;
  final double defensePct;
  final double attackRange;
  final double tauntDuration;
  final List<String> namesEn;
  final List<String> namesAr;

  bool get isRanged =>
      role == ShadowRole.ranger ||
      role == ShadowRole.support ||
      role == ShadowRole.mage;

  bool get isTank => role == ShadowRole.tank || role == ShadowRole.sovereign;

  static ShadowArchetype forKind(EnemyKind kind) => switch (kind) {
    EnemyKind.goblin => const ShadowArchetype(
      role: ShadowRole.skirmisher,
      baseHp: 90,
      baseDmg: 12,
      attackCooldown: 0.70,
      moveSpeed: 4.8,
      defensePct: 0.05,
      attackRange: 1.0,
      tauntDuration: 4.5,
      namesEn: ['Vex', 'Kril', 'Shank'],
      namesAr: ['فيكس', 'كريل', 'شانك'],
    ),
    EnemyKind.archer => const ShadowArchetype(
      role: ShadowRole.ranger,
      baseHp: 72,
      baseDmg: 15,
      attackCooldown: 1.35,
      moveSpeed: 4.0,
      defensePct: 0.04,
      attackRange: 6.2,
      tauntDuration: 4.0,
      namesEn: ['Cinder', 'Ashen', 'Sable'],
      namesAr: ['رماد', 'جمر', 'سابيل'],
    ),
    EnemyKind.brute => const ShadowArchetype(
      role: ShadowRole.tank,
      baseHp: 190,
      baseDmg: 17,
      attackCooldown: 1.25,
      moveSpeed: 3.4,
      defensePct: 0.20,
      attackRange: 1.15,
      tauntDuration: 7.0,
      namesEn: ['Grimrock', 'Bram', 'Bulwark'],
      namesAr: ['الصخر', 'برام', 'الحصن'],
    ),
    EnemyKind.spider => const ShadowArchetype(
      role: ShadowRole.skirmisher,
      baseHp: 82,
      baseDmg: 13,
      attackCooldown: 0.62,
      moveSpeed: 5.2,
      defensePct: 0.06,
      attackRange: 0.95,
      tauntDuration: 4.0,
      namesEn: ['Silkfang', 'Webber', 'Mire'],
      namesAr: ['ناب الحرير', 'ويبر', 'النساج'],
    ),
    EnemyKind.serpent => const ShadowArchetype(
      role: ShadowRole.assassin,
      baseHp: 98,
      baseDmg: 20,
      attackCooldown: 0.95,
      moveSpeed: 5.1,
      defensePct: 0.08,
      attackRange: 1.05,
      tauntDuration: 4.5,
      namesEn: ['Viperis', 'Slink', 'Venom'],
      namesAr: ['أفعوان', 'سلينك', 'سمّ الظل'],
    ),
    EnemyKind.frostElf => const ShadowArchetype(
      role: ShadowRole.ranger,
      baseHp: 130,
      baseDmg: 22,
      attackCooldown: 1.15,
      moveSpeed: 4.2,
      defensePct: 0.10,
      attackRange: 5.8,
      tauntDuration: 4.5,
      namesEn: ['Glacian', 'Rime', 'Frost'],
      namesAr: ['صقيع', 'جليد', 'فروست'],
    ),
    EnemyKind.wisp => const ShadowArchetype(
      role: ShadowRole.support,
      baseHp: 76,
      baseDmg: 16,
      attackCooldown: 1.45,
      moveSpeed: 4.1,
      defensePct: 0.05,
      attackRange: 6.0,
      tauntDuration: 3.5,
      namesEn: ['Luma', 'Aether', 'Glim'],
      namesAr: ['طيف', 'أثير', 'وميض'],
    ),
    EnemyKind.wolf => const ShadowArchetype(
      role: ShadowRole.assassin,
      baseHp: 118,
      baseDmg: 21,
      attackCooldown: 0.72,
      moveSpeed: 5.6,
      defensePct: 0.08,
      attackRange: 1.0,
      tauntDuration: 4.5,
      namesEn: ['Fenrir', 'Fang', 'Noct'],
      namesAr: ['فنرير', 'ناب الليل', 'نوكت'],
    ),
    EnemyKind.golem => const ShadowArchetype(
      role: ShadowRole.tank,
      baseHp: 265,
      baseDmg: 25,
      attackCooldown: 1.55,
      moveSpeed: 3.0,
      defensePct: 0.28,
      attackRange: 1.3,
      tauntDuration: 7.5,
      namesEn: ['Obsid', 'Monolith', 'Titan'],
      namesAr: ['أوبسيديان', 'عملاق الصخر', 'تايتن'],
    ),
    EnemyKind.wraith => const ShadowArchetype(
      role: ShadowRole.mage,
      baseHp: 112,
      baseDmg: 26,
      attackCooldown: 1.50,
      moveSpeed: 4.2,
      defensePct: 0.10,
      attackRange: 6.4,
      tauntDuration: 4.0,
      namesEn: ['Nyx', 'Shade', 'Umbra'],
      namesAr: ['نيكس', 'ظل الفراغ', 'أومبرا'],
    ),
    EnemyKind.boss => const ShadowArchetype(
      role: ShadowRole.sovereign,
      baseHp: 340,
      baseDmg: 38,
      attackCooldown: 1.10,
      moveSpeed: 4.1,
      defensePct: 0.24,
      attackRange: 1.45,
      tauntDuration: 7.5,
      namesEn: ['Igris', 'Beru', 'Iron'],
      namesAr: ['إيغريس', 'بيرو', 'آيرون'],
    ),
  };
}

class ShadowUnit {
  static const int maxShadowLevel = 50;

  ShadowUnit({
    required this.id,
    required this.name,
    required this.sourceKind,
    required this.rank,
    required double damage,
    required double maxHp,
    required this.x,
    required this.y,
    this.tier = ShadowTier.soldier,
    this.shadowLevel = 1,
    this.shadowXp = 0,
  })  : baseDamage = damage,
        baseMaxHp = maxHp,
        hp = maxHp *
            tier.statMultiplier *
            (1.0 + (shadowLevel - 1) * 0.015);

  final String id;
  String name;
  final EnemyKind sourceKind;
  final GateRank rank;
  final double baseDamage;
  final double baseMaxHp;
  ShadowTier tier;
  int shadowLevel;
  int shadowXp;
  double hp;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  double facingX = 1;
  double facingY = 0;
  double attackCooldown = 0;
  double animPhase = 0;
  double flashTimer = 0;
  bool isMoving = false;

  /// Runtime-only deployment and death recovery state (never breaks v1 saves).
  bool deployed = false;
  double reviveTimer = 0;

  ShadowArchetype get archetype => ShadowArchetype.forKind(sourceKind);
  ShadowRole get role => archetype.role;
  double get defensePct => archetype.defensePct;
  bool get isOnReviveCooldown => reviveTimer > 0;
  double get reviveCooldownDuration => sourceKind.isBoss ? 30.0 : 15.0;

  /// Mana cost to summon this shadow individually.
  int get summonManaCost => sourceKind.isBoss
      ? 45 + tier.index * 8
      : 18 + tier.index * 4;

  /// Shard value when dismissing this shadow from the roster.
  int get dismissShardValue =>
      (sourceKind.isBoss ? 18 : 5) + rank.index * 2 + (shadowLevel ~/ 5);

  int get xpToNext => 60 + shadowLevel * 35;
  double get _levelMult => 1.0 + (shadowLevel - 1) * 0.015;

  double get damage => baseDamage * tier.statMultiplier * _levelMult;
  double get maxHp => baseMaxHp * tier.statMultiplier * _levelMult;
  bool get alive => hp > 0;

  static String generateName(EnemyKind kind, int seed, {required bool isAr}) {
    final arch = ShadowArchetype.forKind(kind);
    final pool = isAr ? arch.namesAr : arch.namesEn;
    return pool[seed.abs() % pool.length];
  }

  /// Grants XP to this deployed shadow; returns true if it leveled up.
  bool gainXp(int amount) {
    if (shadowLevel >= maxShadowLevel || amount <= 0) return false;
    shadowXp += amount;
    var leveled = false;
    while (shadowLevel < maxShadowLevel && shadowXp >= xpToNext) {
      shadowXp -= xpToNext;
      shadowLevel++;
      leveled = true;
    }
    if (leveled) hp = maxHp;
    return leveled;
  }
}
