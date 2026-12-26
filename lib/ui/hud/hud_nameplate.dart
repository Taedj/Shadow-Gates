import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../engine/game_controller.dart';
import '../../engine/iso_projection.dart';
import '../design_system.dart';

/// World-space floating nameplate (`LV.X Rank` + thin HP bar) anchored to the
/// projected player position using the exact same 2.5D projection as
/// `DungeonPainter`. Painted outside the cached world layer so the world
/// RepaintBoundary stays intact while the nameplate tracks player movement.
class HudWorldNameplate extends StatefulWidget {
  const HudWorldNameplate({
    super.key,
    required this.controller,
    required this.size,
  });

  final GameController controller;
  final Size size;

  static const double playerHeadHeight = 1.6;

  /// Resolves the screen-space nameplate rect for the current camera state.
  static Rect resolveRect({
    required Size viewport,
    required CameraSnapshot camera,
    required double playerX,
    required double playerY,
  }) {
    final scale = camera.baseScale * camera.zoom;
    final center = Offset(viewport.width * 0.5, viewport.height * 0.54);
    final ground = Offset(
      center.dx + (playerX - camera.x) * scale,
      center.dy +
          (playerY - camera.y) * scale * IsoProjection.ySquash,
    );
    final head = Offset(
      ground.dx,
      ground.dy - playerHeadHeight * scale * 0.9,
    );
    final width = (viewport.height * 0.135).clamp(54.0, 104.0).toDouble();
    final height = (width * 0.36).clamp(18.0, 28.0).toDouble();
    final gap = (viewport.height * 0.018).clamp(3.0, 10.0).toDouble();
    return Rect.fromLTWH(
      head.dx - width / 2,
      head.dy - gap - height,
      width,
      height,
    );
  }

  @override
  State<HudWorldNameplate> createState() => _HudWorldNameplateState();
}

class _HudWorldNameplateState extends State<HudWorldNameplate> {
  late Listenable _repaint;

  @override
  void initState() {
    super.initState();
    _repaint = Listenable.merge([
      widget.controller.frameTick,
      AppLocale.current,
    ]);
  }

  @override
  void didUpdateWidget(covariant HudWorldNameplate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _repaint = Listenable.merge([
        widget.controller.frameTick,
        AppLocale.current,
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: const Key('hud_player_nameplate'),
      child: SizedBox.fromSize(
        size: widget.size,
        child: CustomPaint(
          painter: HudWorldNameplatePainter(
            controller: widget.controller,
            repaint: _repaint,
          ),
        ),
      ),
    );
  }
}

class HudWorldNameplatePainter extends CustomPainter {
  HudWorldNameplatePainter({
    required this.controller,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final GameController controller;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final sim = controller.sim;
    final rect = HudWorldNameplate.resolveRect(
      viewport: size,
      camera: controller.cameraSnapshot,
      playerX: sim.playerX,
      playerY: sim.playerY,
    );
    if (rect.right < 0 ||
        rect.left > size.width ||
        rect.bottom < 0 ||
        rect.top > size.height) {
      return;
    }

    final radius = rect.height / 2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()..color = SgTokens.midnight.withValues(alpha: 0.90),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = SgTokens.spectralCyan.withValues(alpha: 0.52),
    );

    final label = '${AppLocale.t('lv')}${sim.level} ${sim.currentRank.label}';
    final fontSize = (size.height * 0.027).clamp(8.0, 13.0).toDouble();
    final textPainter = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: SgTokens.parchment,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          height: 1.0,
          shadows: const [
            Shadow(color: Colors.black, blurRadius: 2),
          ],
        ),
      ),
      maxLines: 1,
      ellipsis: '…',
      textDirection: AppLocale.isAr ? TextDirection.rtl : TextDirection.ltr,
    )..layout(maxWidth: math.max(1, rect.width - 10));

    final barHeight = math.max(2.0, rect.height * 0.17);
    final barTop = rect.bottom - barHeight - math.max(2.2, rect.height * 0.13);
    final textAreaBottom = barTop;
    final textOffset = Offset(
      rect.center.dx - textPainter.width / 2,
      (rect.top + textAreaBottom - textPainter.height) / 2,
    );
    textPainter.paint(canvas, textOffset);

    final maxHp = sim.derived.maxHp;
    final hpRatio = maxHp <= 0
        ? 0.0
        : (sim.playerHp / maxHp).clamp(0.0, 1.0).toDouble();
    final barRect = Rect.fromLTWH(
      rect.left + math.max(4.0, rect.height * 0.22),
      barTop,
      rect.width - math.max(8.0, rect.height * 0.44),
      barHeight,
    );
    if (barRect.width <= 0) return;
    final barRadius = Radius.circular(barHeight / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(barRect, barRadius),
      Paint()..color = SgTokens.hpBack,
    );
    if (hpRatio > 0) {
      final fillWidth = barRect.width * hpRatio;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(barRect.left, barRect.top, fillWidth, barHeight),
          barRadius,
        ),
        Paint()..color = SgTokens.healthRed,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(barRect, barRadius),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = SgTokens.hairline,
    );
  }

  @override
  bool shouldRepaint(covariant HudWorldNameplatePainter oldDelegate) =>
      oldDelegate.controller != controller;
}
