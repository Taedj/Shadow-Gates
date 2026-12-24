import 'enums.dart';

enum ShadowTier {
  soldier(1, 0, 0, 1.0, 0xFF8B5CF6),
  knight(2, 10, 0, 1.4, 0xFFA855F7),
  eliteKnight(3, 25, 0, 1.85, 0xFF38BDF8),
  commander(4, 50, 1, 2.5, 0xFFFACC15);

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

class ShadowUnit {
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
  })  : baseDamage = damage,
        baseMaxHp = maxHp,
        hp = maxHp * tier.statMultiplier;

  final String id;
  final String name;
  final EnemyKind sourceKind;
  final GateRank rank;
  final double baseDamage;
  final double baseMaxHp;
  ShadowTier tier;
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

  double get damage => baseDamage * tier.statMultiplier;
  double get maxHp => baseMaxHp * tier.statMultiplier;
  bool get alive => hp > 0;
}
