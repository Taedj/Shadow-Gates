import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../design_system.dart';
import '../../core/models/enums.dart';
import '../../core/systems/simulation.dart';
import '../../engine/game_controller.dart';

class HudMapPanel extends StatelessWidget {
  const HudMapPanel({
    super.key,
    required this.controller,
    required this.diameter,
    required this.onClose,
  });

  final GameController controller;
  final double diameter;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return SafeArea(
      child: Card(
        color: SgTokens.obsidian,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(sim.routeObjective ?? AppLocale.t(sim.overworldMap.nameKey)),
                  IconButton(
                    tooltip: AppLocale.t('save_details_close'),
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              HudMinimap(controller: controller, diameter: diameter),
              Wrap(
                spacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  for (final marker in sim.visibleMapLandmarks)
                    Text(
                      (AppLocale.isAr ? marker.nameAr : marker.nameEn) ??
                          AppLocale.t(marker.labelKey),
                      style: const TextStyle(color: SgTokens.emberGold),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Circular functional minimap bound to the live simulation map state.
///
/// Hub mode renders the active overworld map bounds, travel doors, discovered
/// landmarks and the player marker. Dungeon mode renders the arena layout,
/// foes, resources, corpses, shadows and the player marker.
class HudMinimap extends StatelessWidget {
  const HudMinimap({
    super.key,
    required this.controller,
    required this.diameter,
  });

  final GameController controller;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final accent = sim.phase == GamePhase.hub
        ? SgTokens.spectralCyan
        : Color(sim.currentRank.colorHex);
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: diameter,
        child: CustomPaint(
          painter: HudMinimapPainter(
            sim,
            accent: accent,
            repaint: controller.frameTick,
          ),
        ),
      ),
    );
  }
}

class HudMinimapPainter extends CustomPainter {
  HudMinimapPainter(
    this.sim, {
    required this.accent,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final GameSimulation sim;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final diameter = math.min(size.width, size.height);
    if (diameter <= 0) return;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: diameter / 2,
    );
    final center = rect.center;
    final clip = Path()..addOval(rect);

    canvas.save();
    canvas.clipPath(clip);
    // Base night-glass disc.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          colors: [SgTokens.abyss.withValues(alpha: 0.98), SgTokens.obsidian],
        ).createShader(rect),
    );

    if (sim.usesSceneMap) {
      _paintOverworld(canvas, rect);
    } else {
      _paintDungeon(canvas, rect);
    }

    // Subtle inner vignette keeps the circular edge legible.
    canvas.drawCircle(
      center,
      diameter / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.48)],
          stops: const [0.72, 1.0],
        ).createShader(rect),
    );
    canvas.restore();

    // Restrained metallic frame.
    canvas.drawCircle(
      center,
      diameter / 2 - 1.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, diameter * 0.018)
        ..color = accent.withValues(alpha: 0.72),
    );
    canvas.drawCircle(
      center,
      diameter / 2 - math.max(4.2, diameter * 0.052),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = Colors.white.withValues(alpha: 0.10),
    );
    // Four cardinal ticks.
    final tickPaint = Paint()
      ..color = accent.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2;
      final outer = diameter / 2 - 1.2;
      final inner = outer - diameter * 0.045;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + dir * inner, center + dir * outer, tickPaint);
    }
  }

  void _paintOverworld(Canvas canvas, Rect rect) {
    final map = sim.sceneMap;
    final bounds = map.bounds;
    final spanX = math.max(1e-3, bounds.maxX - bounds.minX);
    final spanY = math.max(1e-3, bounds.maxY - bounds.minY);
    // Fit the circular/elliptical territory neatly inside the circular minimap disc.
    final maxSpan = math.max(spanX, spanY);
    final scale = (rect.width * 0.88) / maxSpan;
    final groundRect = Rect.fromCenter(
      center: rect.center,
      width: spanX * scale,
      height: spanY * scale,
    );
    final origin = groundRect.topLeft;

    Offset project(double x, double y) {
      return origin + Offset(x - bounds.minX, y - bounds.minY) * scale;
    }

    // Ground tint from the centralized map asset id, clipped to real oval shape.
    final groundTint = map.groundAssetId.contains('moss')
        ? const Color(0xFF1F3B2D)
        : SgTokens.slate;
    final ovalPath = Path()..addOval(groundRect);
    canvas.save();
    canvas.clipPath(ovalPath);
    canvas.drawOval(
      groundRect,
      Paint()..color = groundTint.withValues(alpha: 0.56),
    );
    // Faint grid for scale.
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 0.8;
    for (var i = 1; i < 4; i++) {
      final gx = origin.dx + groundRect.width * i / 4;
      final gy = origin.dy + groundRect.height * i / 4;
      canvas.drawLine(
        Offset(gx, origin.dy),
        Offset(gx, groundRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(origin.dx, gy),
        Offset(groundRect.right, gy),
        gridPaint,
      );
    }
    canvas.restore();
    canvas.drawOval(
      groundRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = accent.withValues(alpha: 0.42),
    );

    final trailPaint = Paint()
      ..color = const Color(0x998FABA4)
      ..strokeWidth = math.max(1.2, rect.width * 0.008);
    for (final trail in [...map.paths, if (sim.inMappedGate) sim.routeTrail]) {
      var previous = project(trail.first.x, trail.first.y);
      for (final point in trail.skip(1)) {
        final next = project(point.x, point.y);
        canvas.drawLine(previous, next, trailPaint);
        previous = next;
      }
    }

    if (sim.inMappedGate) {
      final path = sim.routeTrail;
      final last = path[path.length - 2];
      canvas.drawCircle(project(last.x, last.y), 3.0, Paint()..color = SgTokens.spectralCyan);
      canvas.drawCircle(project(path.last.x, path.last.y), 4.0,
          Paint()..color = SgTokens.manaCyan..style = PaintingStyle.stroke..strokeWidth = 1.5);
      final rescue = sim.routeRescue;
      if (rescue != null) canvas.drawCircle(project(rescue.x, rescue.y), 3.5, Paint()..color = SgTokens.emberGold);
    }
    if (sim.inMappedGate || sim.inTowerMode) {
      for (final e in sim.enemies) {
        canvas.drawCircle(project(e.x, e.y), e.kind.isBoss ? 3.5 : 2.0, Paint()..color = SgTokens.bloodRed);
      }
    }

    // Travel doors (portal rings).
    final doorPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = SgTokens.manaCyan;
    for (final door in sim.visibleTravelDoors) {
      final pos = project(door.position.x, door.position.y);
      final radius = math.max(2.4, rect.width * 0.035);
      canvas.drawCircle(pos, radius, doorPaint);
      canvas.drawCircle(
        pos,
        radius * 0.35,
        Paint()..color = SgTokens.manaCyan.withValues(alpha: 0.85),
      );
    }

    for (final entry in sim.visibleEntrances) {
      if (entry.gate.pool.isNotEmpty && !sim.gateDiscovered(entry.gate.rank)) continue;
      final pos = project(entry.point.x, entry.point.y);
      canvas.drawCircle(pos, math.max(3.0, rect.width * 0.032),
          Paint()..color = Color(entry.gate.rank.colorHex));
    }

    // Discovered landmarks (always-visible + discovered).
    final landmarkPaint = Paint()..color = SgTokens.emberGold;
    for (final marker in sim.visibleMapLandmarks) {
      final pos = project(marker.position.x, marker.position.y);
      final side = math.max(3.2, rect.width * 0.045);
      final path = Path()
        ..moveTo(pos.dx, pos.dy - side)
        ..lineTo(pos.dx + side, pos.dy)
        ..lineTo(pos.dx, pos.dy + side)
        ..lineTo(pos.dx - side, pos.dy)
        ..close();
      canvas.drawPath(path, landmarkPaint);
    }

    // Player marker oriented by facing direction.
    final player = project(sim.playerX, sim.playerY);
    _paintPlayerMarker(
      canvas,
      player,
      math.max(4.2, rect.width * 0.062),
      math.atan2(sim.facingY, sim.facingX),
    );
  }

  void _paintDungeon(Canvas canvas, Rect rect) {
    final layout = sim.layout;
    final halfW = math.max(1e-3, layout.halfWidth);
    final halfH = math.max(1e-3, layout.halfHeight);
    final drawExtent = rect.width * 0.78;
    final origin = rect.center - Offset(drawExtent / 2, drawExtent / 2);

    Offset project(double x, double y) {
      return origin +
          Offset(
            (x / halfW * 0.5 + 0.5) * drawExtent,
            (y / halfH * 0.5 + 0.5) * drawExtent,
          );
    }

    final arenaRect = Rect.fromLTWH(
      origin.dx,
      origin.dy,
      drawExtent,
      drawExtent,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(arenaRect, const Radius.circular(6)),
      Paint()..color = SgTokens.slate.withValues(alpha: 0.42),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(arenaRect, const Radius.circular(6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = accent.withValues(alpha: 0.55),
    );

    // Pillars.
    final pillarPaint = Paint()
      ..color = const Color(0xFF94A3B8).withValues(alpha: 0.65);
    for (final pillar in layout.pillars) {
      final p = project(pillar.x, pillar.y);
      canvas.drawCircle(p, math.max(1.5, rect.width * 0.022), pillarPaint);
    }

    // Resource nodes.
    final nodePaint = Paint()..color = const Color(0xFF4ADE80);
    for (final node in sim.resourceNodes) {
      if (node.collected) continue;
      canvas.drawCircle(
        project(node.x, node.y),
        math.max(1.6, rect.width * 0.024),
        nodePaint,
      );
    }

    // Extractable corpses.
    final corpsePaint = Paint()..color = const Color(0xFFC084FC);
    for (final corpse in sim.corpses) {
      canvas.drawCircle(
        project(corpse.x, corpse.y),
        math.max(2.0, rect.width * 0.028),
        corpsePaint,
      );
    }

    // Enemies (boss larger).
    final enemyPaint = Paint()..color = SgTokens.bloodRed;
    for (final enemy in sim.enemies) {
      final isBoss = enemy.kind.isBoss;
      canvas.drawCircle(
        project(enemy.x, enemy.y),
        math.max(isBoss ? 3.6 : 2.0, rect.width * (isBoss ? 0.055 : 0.03)),
        enemyPaint,
      );
    }

    // Shadows.
    final shadowPaint = Paint()..color = SgTokens.arcaneViolet;
    for (final shadow in sim.deployedShadows) {
      canvas.drawCircle(
        project(shadow.x, shadow.y),
        math.max(1.8, rect.width * 0.026),
        shadowPaint,
      );
    }

    // Player marker.
    final player = project(sim.playerX, sim.playerY);
    _paintPlayerMarker(
      canvas,
      player,
      math.max(4.2, rect.width * 0.062),
      math.atan2(sim.facingY, sim.facingX),
    );
  }

  void _paintPlayerMarker(
    Canvas canvas,
    Offset position,
    double radius,
    double angle,
  ) {
    canvas.save();
    canvas.translate(position.dx, position.dy);
    canvas.rotate(angle);
    final glow = Paint()..color = const Color(0x5538BDF8);
    canvas.drawCircle(Offset.zero, radius * 1.5, glow);
    final marker = Path()
      ..moveTo(radius, 0)
      ..lineTo(-radius * 0.72, radius * 0.72)
      ..lineTo(-radius * 0.34, 0)
      ..lineTo(-radius * 0.72, -radius * 0.72)
      ..close();
    canvas.drawPath(marker, Paint()..color = SgTokens.spectralCyan);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HudMinimapPainter oldDelegate) =>
      !identical(oldDelegate.sim, sim) || oldDelegate.accent != accent;
}
