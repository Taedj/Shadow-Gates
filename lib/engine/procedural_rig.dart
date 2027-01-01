import 'dart:math';
import 'dart:ui';

import 'package:flutter/painting.dart' show FontWeight, TextPainter, TextSpan, TextStyle;

import '../core/models/entity.dart';
import '../core/models/enums.dart';
import '../core/models/shadow_unit.dart';
import 'iso_projection.dart';
import 'world_art_assets.dart';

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
    String? actionState,
    double? actionElapsed,
    List<String> variantSlots = const [],
  }) {
    final ground = proj.project(x, y);
    final bob = isMoving ? sin(animPhase).abs() * 0.14 : sin(animPhase) * 0.04;
    final base = proj.project(x, y, bob);
    final s = proj.scale * 0.44;
    final facing = SpriteFacing.fromVector(facingX, facingY);
    final dir = facing == SpriteFacing.left ? -1.0 : 1.0;

    // Ground contact shadow
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: s * 2.1, height: s * 0.82),
      Paint()..color = const Color(0x99000000).withValues(alpha: 0.55 * alpha),
    );

    // Optional remote sprite-sheet override (GB-5 + outfits + skill motions) with fallback.
    final baseState = isMoving ? 'walk' : 'idle';
    final hState = actionState ?? baseState;
    final fallbacks = switch (actionState) {
      'skill_slash' => const ['attack', 'idle'],
      'skill_storm' => const ['attack', 'idle'],
      'skill_domain' => const ['cast', 'attack', 'idle'],
      'arise' => const ['cast', 'attack', 'idle'],
      'dash' => const ['walk', 'idle'],
      null => const ['idle'],
      _ => const ['attack', 'idle'],
    };
    if (WorldArtAssets.drawAnchoredMatch(
      canvas,
      [
        for (final slot in [
          ...variantSlots,
          'char.hunter.${hunterClass.name}',
          if (hunterClass != HunterClass.novice) 'char.hunter.novice',
        ]) ...[
          '$slot.$hState',
          if (hState.startsWith('skill_') || hState == 'arise')
            for (final action in fallbacks)
              if (action != 'idle') '$slot.$action',
          slot,
        ],
      ],
      base,
      baseHeight: s * 2.4,
      time: (actionState != null && actionElapsed != null) ? actionElapsed : time,
      state: hState,
      fallbackStates: fallbacks,
      flipX: facingX < 0,
      facing: facing,
      facingX: facingX,
      facingY: facingY,
      opacity: alpha,
    )) {
      return;
    }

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

    if (facing == SpriteFacing.up) {
      final mantle = Path()
        ..moveTo(-s * 0.45, -s * 1.7)
        ..lineTo(s * 0.45, -s * 1.7)
        ..lineTo(s * (0.65 + sway), -s * 0.32)
        ..lineTo(s * sway, -s * 0.16)
        ..lineTo(s * (-0.65 + sway), -s * 0.32)
        ..close();
      canvas.drawPath(
        mantle,
        Paint()..color = const Color(0xFF111827).withValues(alpha: alpha),
      );
      canvas.drawPath(
        mantle,
        Paint()
          ..color = auraColor.withValues(alpha: alpha * 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }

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
    if (facing != SpriteFacing.up) {
      final eye = Paint()
        ..color = auraColor.withValues(alpha: alpha)
        ..strokeWidth = 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(s * 0.12, -s * 2.1), Offset(s * 0.34, -s * 2.12), eye);
      if (facing == SpriteFacing.down) {
        canvas.drawLine(Offset(-s * 0.12, -s * 2.1), Offset(-s * 0.34, -s * 2.12), eye);
      }
    }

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
    final facing = SpriteFacing.fromVector(unit.facingX, unit.facingY);
    final dir = facing == SpriteFacing.left ? -1.0 : 1.0;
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

    final shadowSlot = 'shadow.${unit.tier.name}';
    final attackElapsed = unit.archetype.attackCooldown - unit.attackCooldown;
    final movement = unit.isMoving ? 'walk' : 'idle';
    final state = unit.flashTimer > 0
        ? 'hit'
        : unit.attackCooldown > 0 && attackElapsed < 0.35
        ? 'attack'
        : movement;
    if (WorldArtAssets.drawAnchoredMatch(
      canvas,
      ['$shadowSlot.$state', shadowSlot, 'shadow.soldier.$state', 'shadow.soldier'],
      base,
      baseHeight: s * 2.2,
      time: switch (state) {
        'hit' => max(0.0, 0.14 - unit.flashTimer),
        'attack' => attackElapsed,
        _ => time,
      },
      state: state,
      fallbackStates: [movement],
      flipX: unit.facingX < 0,
      facing: facing,
      facingX: unit.facingX,
      facingY: unit.facingY,
    )) {
      _drawShadowHp(canvas, proj, unit, s, tierColor);
      return;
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

    _drawEyes(canvas, facing, s, -s * 1.55, const Color(0xFF38BDF8));
    if (unit.sourceKind.isBoss || unit.tier == ShadowTier.commander) {
      // Horned knight plume
      final plume = Path()
        ..moveTo(0, -s * 2.15)
        ..quadraticBezierTo(-s * 0.8, -s * 2.85, -s * 1.05, -s * 2.1)
        ..close();
      canvas.drawPath(plume, Paint()..color = tierColor);
    }
    canvas.restore();

    _drawShadowHp(canvas, proj, unit, s, tierColor);
  }

  static void _drawEyes(
    Canvas canvas,
    SpriteFacing facing,
    double scale,
    double y,
    Color color, {
    double centerX = 0,
  }) {
    if (facing == SpriteFacing.up) return;
    final paint = Paint()..color = color;
    final offset = scale * 0.16;
    canvas.drawCircle(Offset(centerX + offset, y), scale * 0.11, paint);
    if (facing == SpriteFacing.down) {
      canvas.drawCircle(Offset(centerX - offset, y), scale * 0.11, paint);
    }
  }

  static void _drawShadowHp(Canvas canvas, IsoProjection proj, ShadowUnit unit, double s, Color tierColor) {
    // Compact shadow HP bar when damaged so players see shadow mortality clearly.
    if (unit.hp < unit.maxHp) {
      final barW = unit.sourceKind.isBoss ? s * 2.1 : s * 1.5;
      final barPos = proj.project(unit.x, unit.y, unit.sourceKind.isBoss ? 2.25 : 1.55);
      final ratio = (unit.hp / max(1.0, unit.maxHp)).clamp(0.0, 1.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: barPos, width: barW, height: 4.5),
          const Radius.circular(3),
        ),
        Paint()..color = const Color(0xCC09090B),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(barPos.dx - barW / 2, barPos.dy - 2.25, barW * ratio, 4.5),
          const Radius.circular(3),
        ),
        Paint()..color = tierColor,
      );
    }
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
    final baseScale = enemy.kind.isBoss
        ? (enemy.tier == EnemyTier.sovereign ? 0.78 : 0.68)
        : (enemy.kind == EnemyKind.brute ? 0.5 : 0.36) * enemy.tier.sizeScale;
    final s = proj.scale * baseScale;
    final facing = SpriteFacing.fromVector(enemy.facingX, enemy.facingY);
    final dir = facing == SpriteFacing.left ? -1.0 : 1.0;
    final tint = enemy.flashTimer > 0
        ? const Color(0xFFFFFFFF)
        : Color(enemy.kind.colorHex);

    // Ground shadow
    canvas.drawOval(
      Rect.fromCenter(center: ground, width: s * 2.2, height: s * 0.9),
      Paint()..color = const Color(0x88000000),
    );

    // Optional remote sprite-sheet override (GB-5 + live scale/anchor) with fallback.
    final movement = enemy.isMoving ? 'walk' : 'idle';
    final eState = enemy.isTelegraphing ? 'attack' : enemy.flashTimer > 0 ? 'hit' : movement;
    if (WorldArtAssets.drawAnchoredMatch(
      canvas,
      [
        if (enemy.assetSlot != null) '${enemy.assetSlot}.$eState',
        if (enemy.assetSlot != null) enemy.assetSlot!,
        'enemy.${enemy.kind.name.toLowerCase()}.$eState',
        'enemy.${enemy.kind.name.toLowerCase()}',
      ],
      base,
      baseHeight: s * 2.6,
      time: switch (eState) {
        'attack' => max(0.0, enemy.telegraphMax - enemy.telegraphTimer),
        'hit' => max(0.0, 0.14 - enemy.flashTimer),
        _ => time,
      },
      state: eState,
      fallbackStates: [movement],
      flipX: enemy.facingX < 0,
      facing: facing,
      facingX: enemy.facingX,
      facingY: enemy.facingY,
    )) {
      _drawEnemyIndicators(canvas, proj, enemy, s, tint);
      return;
    }

    // Tier ground aura (elite / miniBoss / sovereign)
    if (enemy.tier == EnemyTier.elite ||
        enemy.tier == EnemyTier.miniBoss ||
        enemy.tier == EnemyTier.sovereign) {
      final aura = Color(enemy.tier.auraHex);
      final pulse = 1.0 + sin(time * (enemy.tier == EnemyTier.sovereign ? 7.0 : 4.2)) * 0.08;
      canvas.drawOval(
        Rect.fromCenter(
          center: ground,
          width: s * 2.75 * pulse,
          height: s * 1.15 * pulse,
        ),
        Paint()
          ..color = aura.withValues(alpha: enemy.tier == EnemyTier.elite ? 0.55 : 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = enemy.tier == EnemyTier.elite ? 1.8 : 2.6,
      );
      if (enemy.tier == EnemyTier.sovereign) {
        canvas.drawOval(
          Rect.fromCenter(
            center: ground,
            width: s * 3.35 * (2.0 - pulse),
            height: s * 1.42 * (2.0 - pulse),
          ),
          Paint()
            ..color = const Color(0x99FACC15)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8,
        );
      }
    }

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
      final rankAccent = enemy.flashTimer > 0
          ? const Color(0xFFFFFFFF)
          : Color(enemy.rank.colorHex);
      // Rank-distinct sovereign halo ring behind boss
      canvas.drawCircle(
        Offset(0, -s * 1.95),
        s * 1.05,
        Paint()
          ..color = rankAccent.withValues(alpha: 0.24)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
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
          ..color = rankAccent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6,
      );
      // Boss horns tinted by GateRank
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
      canvas.drawPath(leftHorn, Paint()..color = rankAccent);
      canvas.drawPath(rightHorn, Paint()..color = rankAccent);
      // Sovereign crown diamond for A/S/RED bosses
      if (enemy.rank.index >= GateRank.a.index) {
        final gem = Path()
          ..moveTo(0, -s * 3.35)
          ..lineTo(s * 0.16, -s * 3.05)
          ..lineTo(0, -s * 2.78)
          ..lineTo(-s * 0.16, -s * 3.05)
          ..close();
        canvas.drawPath(gem, Paint()..color = rankAccent);
      }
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
    } else if (enemy.kind == EnemyKind.spider) {
      // Web Skitterer: rounded thorax + 6 animated legs + glowing fangs
      final legP = Paint()
        ..color = tint
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 3; i++) {
        final sway = sin(enemy.animPhase * 2.2 + i * 1.3) * s * 0.22;
        final ly = -s * (0.45 + i * 0.22);
        canvas.drawLine(Offset(-s * 0.35, ly), Offset(-s * 1.05, ly + s * 0.35 + sway), legP);
        canvas.drawLine(Offset(s * 0.35, ly), Offset(s * 1.05, ly + s * 0.35 - sway), legP);
      }
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, -s * 0.65), width: s * 1.15, height: s * 0.85),
        Paint()..color = const Color(0xFF142110),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, -s * 0.65), width: s * 1.15, height: s * 0.85),
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      _drawEyes(canvas, facing, s, -s * 0.72, const Color(0xFFBEF264));
    } else if (enemy.kind == EnemyKind.serpent) {
      // Swamp Viper: S-curve coiled serpent + flared hood
      final coil = sin(enemy.animPhase * 1.6) * s * 0.22;
      final p = Path()
        ..moveTo(-s * 0.9, -s * 0.15)
        ..quadraticBezierTo(-s * 0.2, -s * 0.8 + coil, s * 0.15, -s * 1.35)
        ..quadraticBezierTo(s * 0.55, -s * 1.9, s * 0.1, -s * 2.1);
      canvas.drawPath(
        p,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.38
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(s * 0.15, -s * 1.65), width: s * 0.85, height: s * 0.72),
        Paint()..color = const Color(0xFF064E3B),
      );
      _drawEyes(canvas, facing, s, -s * 1.72, const Color(0xFFFACC15), centerX: s * 0.15);
    } else if (enemy.kind == EnemyKind.wisp) {
      // Frost Wisp: floating 6-point crystal + orbiting shards
      final hover = -s * 1.35 + sin(enemy.animPhase) * s * 0.22;
      final crystal = Path()
        ..moveTo(0, hover - s * 0.72)
        ..lineTo(s * 0.52, hover)
        ..lineTo(0, hover + s * 0.72)
        ..lineTo(-s * 0.52, hover)
        ..close();
      canvas.drawPath(crystal, Paint()..color = const Color(0xFF0E7490));
      canvas.drawPath(
        crystal,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      for (var i = 0; i < 3; i++) {
        final a = time * 3.0 + i * (pi * 2 / 3);
        canvas.drawCircle(
          Offset(cos(a) * s * 0.85, hover + sin(a) * s * 0.38),
          s * 0.12,
          Paint()..color = const Color(0xFFE0F2FE),
        );
      }
    } else if (enemy.kind == EnemyKind.wolf) {
      // Ice Wolf / Hellhound: sleek quadruped silhouette
      final stride = sin(enemy.animPhase * 2.4) * s * 0.25;
      final leg = Paint()
        ..color = tint
        ..strokeWidth = s * 0.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(-s * 0.55, -s * 0.55), Offset(-s * 0.6 + stride, 0), leg);
      canvas.drawLine(Offset(s * 0.45, -s * 0.55), Offset(s * 0.5 - stride, 0), leg);
      final body = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(0, -s * 0.78), width: s * 1.45, height: s * 0.68),
        Radius.circular(s * 0.28),
      );
      canvas.drawRRect(body, Paint()..color = const Color(0xFF172554));
      canvas.drawRRect(
        body,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      // Pointed ears & eye
      canvas.save();
      if (!facing.isSide) canvas.translate(-s * 0.65, 0);
      final head = Path()
        ..moveTo(s * 0.45, -s * 1.05)
        ..lineTo(s * 0.65, -s * 1.45)
        ..lineTo(s * 0.95, -s * 0.98)
        ..close();
      canvas.drawPath(head, Paint()..color = tint);
      _drawEyes(canvas, facing, s, -s * 1.05, const Color(0xFF38BDF8), centerX: s * 0.65);
      canvas.restore();
    } else if (enemy.kind == EnemyKind.golem) {
      // Flame Golem: massive faceted monolith torso + floating rock fists
      final torso = Path()
        ..moveTo(-s * 0.85, -s * 0.25)
        ..lineTo(-s * 1.05, -s * 1.55)
        ..lineTo(0, -s * 2.2)
        ..lineTo(s * 1.05, -s * 1.55)
        ..lineTo(s * 0.85, -s * 0.25)
        ..close();
      canvas.drawPath(torso, Paint()..color = const Color(0xFF271712));
      canvas.drawPath(
        torso,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8,
      );
      final fistBob = sin(enemy.animPhase) * s * 0.16;
      canvas.drawCircle(Offset(-s * 1.25, -s * 0.95 + fistBob), s * 0.34, Paint()..color = const Color(0xFF431407));
      canvas.drawCircle(Offset(s * 1.25, -s * 0.95 - fistBob), s * 0.34, Paint()..color = const Color(0xFF431407));
      // Glowing magma core
      canvas.drawCircle(Offset(0, -s * 1.15), s * 0.26, Paint()..color = tint);
    } else if (enemy.kind == EnemyKind.wraith) {
      // Abyss Wraith: drifting tattered cloak + glowing twin eyes
      final hover = sin(enemy.animPhase * 1.4) * s * 0.18;
      final cloak = Path()
        ..moveTo(-s * 0.65, hover - s * 0.1)
        ..quadraticBezierTo(-s * 0.78, hover - s * 1.45, 0, hover - s * 2.25)
        ..quadraticBezierTo(s * 0.78, hover - s * 1.45, s * 0.65, hover - s * 0.1)
        ..lineTo(s * 0.2, hover - s * 0.45)
        ..lineTo(0, hover - s * 0.05)
        ..lineTo(-s * 0.2, hover - s * 0.45)
        ..close();
      canvas.drawPath(cloak, Paint()..color = const Color(0xFF1E1033));
      canvas.drawPath(
        cloak,
        Paint()
          ..color = tint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
      _drawEyes(canvas, facing, s, hover - s * 1.52, const Color(0xFFE879F9));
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

    if (enemy.kind.isBoss || const {
      EnemyKind.goblin, EnemyKind.brute, EnemyKind.archer, EnemyKind.frostElf,
      EnemyKind.golem, EnemyKind.wisp,
    }.contains(enemy.kind)) {
      final eyeHeight = switch (enemy.kind) {
        EnemyKind.goblin => 1.75,
        EnemyKind.wisp => 1.35,
        _ => enemy.kind.isBoss ? 2.15 : 1.95,
      };
      _drawEyes(canvas, facing, s, -s * eyeHeight, tint);
    }
    canvas.restore();

    _drawEnemyIndicators(canvas, proj, enemy, s, tint);
  }

  static void _drawEnemyIndicators(Canvas canvas, IsoProjection proj, EnemyEntity enemy, double s, Color tint) {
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
    if (!enemy.kind.isBoss && enemy.tier != EnemyTier.normal) {
      final tag = enemy.tier == EnemyTier.miniBoss
          ? 'Lv.${enemy.level} ◆'
          : 'Lv.${enemy.level} ★';
      final color = enemy.tier == EnemyTier.miniBoss
          ? const Color(0xFFF59E0B)
          : const Color(0xFFFACC15);
      final tp = TextPainter(
        text: TextSpan(
          text: tag,
          style: TextStyle(
            color: color,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(barPos.dx - tp.width / 2, barPos.dy - tp.height - 5));
    }
  }
}
