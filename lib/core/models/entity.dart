import 'enums.dart';
import 'quest.dart';

class Vec2 {
  const Vec2(this.x, this.y);
  final double x;
  final double y;
}

class PillarProp {
  const PillarProp({
    required this.x,
    required this.y,
    required this.radius,
    required this.height,
  });

  final double x;
  final double y;
  final double radius;
  final double height;
}

class EnemyEntity {
  EnemyEntity({
    required this.id,
    required this.kind,
    required this.rank,
    required this.x,
    required this.y,
    required this.maxHp,
    required this.damage,
    required this.speed,
    this.roomSlot,
    this.level = 1,
    this.tier = EnemyTier.normal,
    this.assetSlot,
    this.hitEffect,
    this.hitSound,
    this.hitboxRadius,
  }) : hp = maxHp;

  final String id;
  final EnemyKind kind;
  final GateRank rank;
  /// Index within the current mapped encounter, stable across retries.
  final int? roomSlot;
  final int level;
  final EnemyTier tier;
  final String? assetSlot;
  final String? hitEffect;
  final String? hitSound;
  final double? hitboxRadius;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  double facingX = -1;
  double facingY = 0;
  final double maxHp;
  double hp;
  final double damage;
  final double speed;

  double attackCooldown = 0.8;
  double telegraphTimer = 0;
  double telegraphMax = 0;
  double targetX = 0;
  double targetY = 0;
  double flashTimer = 0;
  double squash = 1.0;
  double animPhase = 0;
  bool isMoving = false;

  /// Runtime aggro state so monsters retaliate against the specific shadow that hit them.
  String? aggroShadowId;
  double aggroTimer = 0;

  bool get isTelegraphing => telegraphTimer > 0;
  bool get alive => hp > 0;
  double get radius =>
      (hitboxRadius ?? (kind.isBoss ? 0.72 : (kind == EnemyKind.brute ? 0.5 : 0.36))) *
      (kind.isBoss ? (tier == EnemyTier.sovereign ? 1.12 : 1.0) : tier.sizeScale);
}

class ExtractableCorpse {
  ExtractableCorpse({
    required this.id,
    required this.kind,
    required this.rank,
    required this.x,
    required this.y,
    required this.ttl,
    required this.chance,
    this.attemptsLeft = 3,
    this.maxAttempts = 3,
  });

  final String id;
  final EnemyKind kind;
  final GateRank rank;
  final double x;
  final double y;
  double ttl;
  final double chance;
  int attemptsLeft;
  final int maxAttempts;
}

class Projectile {
  Projectile({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.damage,
    required this.fromPlayer,
    required this.colorHex,
    this.skill,
    this.vfxSlot,
    this.radius = 0.2,
    this.ttl = 2.0,
  }) : initialTtl = ttl;

  double x;
  double y;
  final double vx;
  final double vy;
  final double damage;
  final bool fromPlayer;
  final SkillId? skill;
  final String? vfxSlot;
  final double initialTtl;
  final int colorHex;
  final double radius;
  double ttl;
}

class SlashArc {
  SlashArc({
    required this.x,
    required this.y,
    required this.angle,
    required this.range,
    required this.colorHex,
    this.duration = 0.22,
    this.vfxSlot,
  }) : maxDuration = duration;

  final double x;
  final double y;
  final double angle;
  final double range;
  final String? vfxSlot;
  final int colorHex;
  double duration;
  final double maxDuration;

  double get progress => 1.0 - (duration / maxDuration).clamp(0.0, 1.0);
}

class CombatEffect {
  CombatEffect(this.slot, this.x, this.y, this.size);

  final String slot;
  final double x;
  final double y;
  final double size;
  double elapsed = 0;
}

class AfterImage {
  AfterImage({
    required this.x,
    required this.y,
    required this.facingX,
    this.facingY = 0,
    required this.colorHex,
    this.ttl = 0.26,
  }) : maxTtl = ttl;

  final double x;
  final double y;
  final double facingX;
  final double facingY;
  final int colorHex;
  double ttl;
  final double maxTtl;
}

class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.z,
    required this.vx,
    required this.vy,
    required this.vz,
    required this.colorHex,
    required this.size,
    required this.ttl,
  }) : maxTtl = ttl;

  double x;
  double y;
  double z;
  double vx;
  double vy;
  double vz;
  final int colorHex;
  final double size;
  double ttl;
  final double maxTtl;
}

class FloatingText {
  FloatingText({
    required this.x,
    required this.y,
    required this.z,
    required this.text,
    required this.colorHex,
    this.isCrit = false,
    this.ttl = 0.85,
  }) : maxTtl = ttl;

  double x;
  double y;
  double z;
  final String text;
  final int colorHex;
  final bool isCrit;
  double ttl;
  final double maxTtl;
}

class TelegraphZone {
  TelegraphZone({
    required this.x,
    required this.y,
    required this.radius,
    required this.duration,
    required this.colorHex,
  }) : maxDuration = duration;

  final double x;
  final double y;
  final double radius;
  double duration;
  final double maxDuration;
  final int colorHex;

  double get progress => 1.0 - (duration / maxDuration).clamp(0.0, 1.0);
}

enum HazardKind { web, frost, abyssFire }

class HazardZone {
  HazardZone({
    required this.kind,
    required this.x,
    required this.y,
    required this.radius,
    required this.phaseOffset,
  });

  final HazardKind kind;
  final double x;
  final double y;
  final double radius;
  final double phaseOffset;
  double tickTimer = 0;
}

class ResourceNode {
  ResourceNode({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.amount,
    required this.silverBonus,
  });

  final String id;
  final ResourceKind kind;
  final double x;
  final double y;
  final int amount;
  final int silverBonus;
  bool collected = false;
}

class RemoteHunter {
  RemoteHunter({
    required this.id,
    this.x = 1.5,
    this.y = 0,
    this.facingX = 1,
    this.facingY = 0,
    this.animPhase = 0,
  });

  final String id;
  double x;
  double y;
  double facingX;
  double facingY;
  double animPhase;
}
