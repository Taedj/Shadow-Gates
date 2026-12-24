import 'dart:math';
import 'dart:ui';

import '../core/models/entity.dart';
import '../core/models/enums.dart';
import '../core/models/shadow_unit.dart';
import 'iso_projection.dart';

/// Generates stylized 2.5D character, monster, boss, and shadow rigs procedurally
/// with spring-like motion, squash/stretch, rarity weapons, and aura cosmetics.
class ProceduralRig {
  static void drawHunter(
    Canvas canvas,
    IsoProjection proj, {
    required double x,
    required double y,
    required double facingX,
    required double facingY,
    required double animPhase,
    required double squash,
    required double flash,
    required AuraSkin aura,
    required ItemRarity weaponRarity,
    required HunterClass hunterClass,
    required double time,
    double alpha = 1.0,
    bool isMoving = false,
  }) {
    final ground = proj.project(x, y);
    final bob = isMoving ? sin(animPhase).abs() * 0.14 : sin(animPhase) * 0.04;
    final base = proj.project(x, y, bob);
    final s = proj.scale * 0.44;
    final dir = facingX >= 0 ? 1.0 : -1.0;

    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: s * 2.1, height: s * 0.82),
      Paint()..color = const Color(0x99000000).withValues(alpha: 0.55 * alpha),
    );

    // Aura cosmetic ring
    final auraColor = Color(aura.colorHex);
    if (alpha > 0.7) {
      final pulse = 1.0 + sin(time * 4.5) * 0.08;
      canvas.drawOval(
        Rect.fromCenter(
          center: ground,
          width: s * 2.8 * pulse,
          height: s * 1.15 * pulse,
        ),
        Paint()
          ..color = auraColor.withValues(alpha: aura.isPrestige ? 0.55 : 0.34)
          ..style = PaintingStyle.stroke
          ..strokeWidth = aura.isPrestige ? 2.6 : 1.8,
      );
      if (aura.isPrestige) {
        for (var i = 0; i < 4; i++) {
          final a = time * 2.8 + i * (pi / 2);
          final orb = Offset(
            ground.dx + cos(a) * s * 1.45,
            ground.dy + sin(a) * s * 0.58 - s * 0.65,
          );
          canvas.drawCircle(
            orb,
            3.2,
            Paint()..color = auraColor.withValues(alpha: 0.9),
          );
        }
      }
    }

    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(dir * (1.0 / max(0.75, squash)), squash);

    // Animated flowing cloak (spring sway)
    final sway = sin(animPhase * 0.9 - 0.6) * (isMoving ? 0.38 : 0.14);
    final cloakPath = Path()
      ..moveTo(-s * 0.3, -s * 1.65)
      ..lineTo(s * 0.25, -s * 1.65)
      ..quadraticBezierTo(
        -s * (0.9 + sway),
        -s * 0.75,
        -s * (1.15 + sway * 1.3),
        -s * 0.1,
      )
      ..quadraticBezierTo(-s * 0.35, -s * 0.25, -s * 0.15, -s * 0.85)
      ..close();
    canvas.drawPath(
      cloakPath,
      Paint()
        ..color = (hunterClass == HunterClass.monarch
                ? const Color(0xFF1E1B4B)
                : const Color(0xFF111827))
            .withValues(alpha: 0.94 * alpha),
    );
    canvas.drawPath(
      cloakPath,
      Paint()
        ..color = auraColor.withValues(alpha: 0.5 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Legs (animated stride)
    final stride = isMoving ? sin(animPhase) * s * 0.35 : 0.0;
    final legPaint = Paint()
      ..color = const Color(0xFF0F172A).withValues(alpha: alpha)
      ..strokeWidth = s * 0.32
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(-s * 0.2, -s * 0.65), Offset(-s * 0.2 + stride, -s * 0.05), legPaint);
    canvas.drawLine(Offset(s * 0.2, -s * 0.65), Offset(s * 0.2 - stride, -s * 0.05), legPaint);

    // Armored torso
    final torsoColor = flash > 0
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF1E293B);
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(0, -s * 1.25), width: s * 0.96, height: s * 1.15),
      Radius.circular(s * 0.25),
    );
    canvas.drawRRect(torsoRect, Paint()..color = torsoColor.withValues(alpha: alpha));
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..color = auraColor.withValues(alpha: 0.65 * alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Head & glowing Hunter eyes
    canvas.drawCircle(
      Offset(0, -s * 2.1),
      s * 0.44,
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: alpha),
    );
    // Hair/hood tuft
    final hairPath = Path()
      ..moveTo(-s * 0.46, -s * 2.08)
      ..quadraticBezierTo(-s * 0.15, -s * 2.75, s * 0.48, -s * 2.2)
      ..lineTo(s * 0.2, -s * 2.05)
      ..close();
    canvas.drawPath(
      hairPath,
      Paint()..color = const Color(0xFF020617).withValues(alpha: alpha),
    );
    // Glowing eye slit
    canvas.drawLine(
      Offset(s * 0.12, -s * 2.1),
      Offset(s * 0.34, -s * 2.12),
      Paint()
        ..color = auraColor.withValues(alpha: alpha)
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round,
    );

    // Procedural weapon scaled & colored by equipped rarity
    final weaponColor = Color(weaponRarity.colorHex);
    final bladeLen = s * (1.25 + weaponRarity.index * 0.14);
    final swing = sin(animPhase * 0.5) * 0.18;
    canvas.save();
    canvas.translate(s * 0.42, -s * 1.15);
    canvas.rotate(-0.55 + swing);
    // Outer rarity bloom glow on Rare+ weapons
    if (weaponRarity.index >= ItemRarity.rare.index) {
      canvas.drawLine(
        Offset.zero,
        Offset(bladeLen * 1.04, 0),
        Paint()
          ..color = weaponColor.withValues(alpha: 0.36 * alpha)
          ..strokeWidth = s * 0.46
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawLine(
      Offset.zero,
      Offset(bladeLen, 0),
      Paint()
        ..color = weaponColor.withValues(alpha: alpha)
        ..strokeWidth = s * 0.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(s * 0.18, 0),
      Offset(bladeLen * 0.9, 0),
      Paint()
        ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.78 * alpha)
        ..strokeWidth = s * 0.06
        ..strokeCap = StrokeCap.round,
    );
    // Crossguard hilt
    canvas.drawLine(
      Offset(s * 0.12, -s * 0.24),
      Offset(s * 0.12, s * 0.24),
      Paint()
        ..color = const Color(0xFFE2E8F0).withValues(alpha: alpha)
        ..strokeWidth = s * 0.12
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    canvas.restore();
  }

  static void drawShadowUnit(
    Canvas canvas,
    IsoProjection proj,
    ShadowUnit unit,
    double time,
  ) {
    final ground = proj.project(unit.x, unit.y);
    final hover = 0.08 + sin(unit.animPhase) * 0.08;
    final base = proj.project(unit.x, unit.y, hover);
    final s = proj.scale * (unit.sourceKind.isBoss ? 0.52 : 0.36 + unit.tier.index * 0.03);
    final dir = unit.facingX >= 0 ? 1.0 : -1.0;
    final tierColor = Color(unit.tier.auraColorHex);

    // Smoky pool colored by evolution tier
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: s * 2.25, height: s * 0.88),
      Paint()..color = tierColor.withValues(alpha: 0.42),
    );

    if (unit.tier.index >= ShadowTier.knight.index) {
      canvas.drawOval(
        Rect.fromCenter(center: ground, width: s * 2.65, height: s * 1.08),
        Paint()
          ..color = tierColor.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = unit.tier == ShadowTier.commander ? 2.4 : 1.5,
      );
    }

    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(dir, 1.0);

    // Shadow silhouette flame body
    final body = Path()
      ..moveTo(-s * 0.5, 0)
      ..quadraticBezierTo(-s * 0.65, -s * 1.3, 0, -s * 2.2)
      ..quadraticBezierTo(s * 0.65, -s * 1.3, s * 0.5, 0)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFF090418));
    canvas.drawPath(
      body,
      Paint()
        ..color = tierColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit.tier == ShadowTier.commander ? 2.6 : 2.0,
    );

    // Eyes
    canvas.drawCircle(Offset(s * 0.16, -s * 1.55), s * 0.12, Paint()..color = const Color(0xFF38BDF8));
    if (unit.sourceKind.isBoss || unit.tier == ShadowTier.commander) {
      // Horned knight plume
      final plume = Path()
        ..moveTo(0, -s * 2.15)
        ..quadraticBezierTo(-s * 0.8, -s * 2.85, -s * 1.05, -s * 2.1)
        ..close();
      canvas.drawPath(plume, Paint()..color = tierColor);
    }
    canvas.restore();
  }

  static void drawEnemy(
    Canvas canvas,
    IsoProjection proj,
    EnemyEntity enemy,
    double time,
  ) {
    final ground = proj.project(enemy.x, enemy.y);
    final bob = sin(enemy.animPhase).abs() * (enemy.kind.isBoss ? 0.12 : 0.08);
    final base = proj.project(enemy.x, enemy.y, bob);
    final s = proj.scale * (enemy.kind.isBoss ? 0.68 : (enemy.kind == EnemyKind.brute ? 0.5 : 0.36));
    final dir = enemy.facingX >= 0 ? 1.0 : -1.0;
    final tint = enemy.flashTimer > 0
        ? const Color(0xFFFFFFFF)
        : Color(enemy.kind.colorHex);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: s * 2.2, height: s * 0.9),
      Paint()..color = const Color(0x88000000),
    );

    // Boss Phase 2 Enrage Aura (< 50% HP)
    if (enemy.kind.isBoss && enemy.hp < enemy.maxHp * 0.5) {
      final pulse = 1.0 + sin(time * 9.0) * 0.1;
      canvas.drawOval(
        Rect.fromCenter(
          center: ground,
          width: s * 3.1 * pulse,
          height: s * 1.3 * pulse,
        ),
        Paint()
          ..color = const Color(0xAAEF4444)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8,
      );
    }

    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.scale(dir * (1.0 / max(0.75, enemy.squash)), enemy.squash);

    // Body silhouette varies by EnemyKind
    if (enemy.kind.isBoss) {
      final mantle = Path()
        ..moveTo(-s * 0.95, -s * 0.1)
        ..lineTo(-s * 0.65, -s * 2.1)
        ..lineTo(0, -s * 2.65)
        ..lineTo(s * 0.65, -s * 2.1)
        ..lineTo(s * 0.95, -s * 0.1)
        ..close();
      canvas.drawPath(mantle, Paint()..color = const Color(0xFF1F1228));
      canvas.drawPath(
        mantle,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      // Boss horns
      final leftHorn = Path()
        ..moveTo(-s * 0.3, -s * 2.45)
        ..lineTo(-s * 0.72, -s * 3.1)
        ..lineTo(-s * 0.08, -s * 2.6)
        ..close();
      final rightHorn = Path()
        ..moveTo(s * 0.3, -s * 2.45)
        ..lineTo(s * 0.72, -s * 3.1)
        ..lineTo(s * 0.08, -s * 2.6)
        ..close();
      canvas.drawPath(leftHorn, Paint()..color = tint);
      canvas.drawPath(rightHorn, Paint()..color = tint);
    } else if (enemy.kind == EnemyKind.brute) {
      // Heavy armored Iron Brute with wide shoulders & spiked pauldrons
      final tank = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -s * 1.15), width: s * 1.55, height: s * 1.45),
        Radius.circular(s * 0.35),
      );
      canvas.drawRRect(tank, Paint()..color = const Color(0xFF1E293B));
      canvas.drawRRect(
        tank,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      canvas.drawCircle(Offset(0, -s * 2.0), s * 0.44, Paint()..color = const Color(0xFF334155));
      canvas.drawLine(
        Offset(-s * 0.65, -s * 1.75),
        Offset(s * 0.65, -s * 1.75),
        Paint()
          ..color = tint
          ..strokeWidth = 3.0,
      );
    } else if (enemy.kind == EnemyKind.archer) {
      // Hooded Ash Archer with curved glowing bow
      final cloak = Path()
        ..moveTo(-s * 0.48, 0)
        ..lineTo(-s * 0.35, -s * 1.8)
        ..lineTo(0, -s * 2.35)
        ..lineTo(s * 0.38, -s * 1.75)
        ..lineTo(s * 0.48, 0)
        ..close();
      canvas.drawPath(cloak, Paint()..color = const Color(0xFF271710));
      canvas.drawPath(
        cloak,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.9,
      );
      // Curved bow
      canvas.drawArc(
        Rect.fromCenter(center: Offset(s * 0.55, -s * 1.25), width: s * 0.65, height: s * 1.25),
        -pi * 0.48,
        pi * 0.96,
        false,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    } else if (enemy.kind == EnemyKind.frostElf) {
      // Tall crystalline Frost Lancer with floating ice spear
      final body = Path()
        ..moveTo(-s * 0.42, 0)
        ..lineTo(-s * 0.25, -s * 2.0)
        ..lineTo(0, -s * 2.45)
        ..lineTo(s * 0.25, -s * 2.0)
        ..lineTo(s * 0.42, 0)
        ..close();
      canvas.drawPath(body, Paint()..color = const Color(0xFF0C2340));
      canvas.drawPath(
        body,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      // Ice spear
      canvas.drawLine(
        Offset(-s * 0.2, -s * 0.8),
        Offset(s * 1.15, -s * 1.75),
        Paint()
          ..color = const Color(0xFF7DD3FC)
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round,
      );
    } else {
      // Goblin Stalker: crouched nimble silhouette with pointed ears
      final bodyRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -s * 0.95), width: s * 0.98, height: s * 1.18),
        Radius.circular(s * 0.35),
      );
      canvas.drawRRect(bodyRect, Paint()..color = const Color(0xFF142419));
      canvas.drawRRect(
        bodyRect,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawCircle(Offset(0, -s * 1.75), s * 0.42, Paint()..color = const Color(0xFF1A2E20));
      final ear = Path()
        ..moveTo(-s * 0.28, -s * 1.92)
        ..lineTo(-s * 0.82, -s * 2.28)
        ..lineTo(-s * 0.12, -s * 1.72)
        ..close();
      canvas.drawPath(ear, Paint()..color = tint);
    }

    // Glowing eyes
    canvas.drawCircle(Offset(s * 0.18, -s * (enemy.kind.isBoss ? 2.15 : 1.95)), s * 0.11, Paint()..color = tint);
    canvas.restore();

    // Overhead HP bar (clean, crisp)
    final barW = enemy.kind.isBoss ? s * 2.4 : s * 1.75;
    final barPos = proj.project(enemy.x, enemy.y, enemy.kind.isBoss ? 2.75 : 1.65);
    final hpRatio = (enemy.hp / enemy.maxHp).clamp(0.0, 1.0);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: barPos, width: barW, height: enemy.kind.isBoss ? 7 : 5),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xCC09090B),
    );
    final fillLeft = barPos.dx - barW / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(fillLeft, barPos.dy - (enemy.kind.isBoss ? 3.5 : 2.5), barW * hpRatio, enemy.kind.isBoss ? 7 : 5),
        const Radius.circular(4),
      ),
      Paint()..color = enemy.kind.isBoss ? const Color(0xFFEF4444) : tint,
    );
  }
}
