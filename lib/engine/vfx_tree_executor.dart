import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../core/models/vfx_effect_tree.dart';

/// Live playback instance of a [VfxEffectTree].
class ActiveVfxInstance {
  ActiveVfxInstance({
    required this.tree,
    required this.worldOrigin,
    this.facingAngle = 0.0,
    this.elapsed = 0.0,
  });

  final VfxEffectTree tree;
  final Offset worldOrigin;
  final double facingAngle;
  double elapsed;

  bool get isFinished {
    if (tree.elements.any((e) => e.envelope.loop)) return false;
    return elapsed >= tree.totalDuration;
  }
}

/// Deterministic Flutter [Canvas] executor for [VfxEffectTree] assets.
///
/// Honors [reducedMotion] by suppressing [VfxKind.screenPulse] and halving
/// decorative particle counts while keeping primary attack/ring silhouettes clear.
class VfxTreeExecutor {
  const VfxTreeExecutor();

  void paint({
    required Canvas canvas,
    required Size viewportSize,
    required ActiveVfxInstance instance,
    required Offset Function(Offset worldPos) project,
    required double pixelsPerUnit,
    bool reducedMotion = false,
  }) {
    final screenCenter = project(instance.worldOrigin);
    for (final el in instance.tree.elements) {
      final weight = el.envelope.evaluate(instance.elapsed);
      if (weight <= 0.001) continue;
      if (reducedMotion && el.kind == VfxKind.screenPulse) continue;

      final progress = ((instance.elapsed - el.envelope.start) / el.envelope.duration)
          .clamp(0.0, 1.0);
      final baseColor = Color.lerp(
        Color(el.colorStartArgb),
        Color(el.colorEndArgb),
        progress,
      )!;
      final paint = Paint()
        ..color = baseColor.withValues(alpha: baseColor.a * weight)
        ..blendMode = el.blend == VfxBlend.additive ? BlendMode.plus : BlendMode.srcOver;

      switch (el.kind) {
        case VfxKind.ring:
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = (el.sizeStart + (el.sizeEnd - el.sizeStart) * progress)
                .clamp(0.5, 40.0);
          final r = math.max(1.0, el.radius * pixelsPerUnit * (0.25 + 0.75 * progress));
          canvas.drawOval(
            Rect.fromCenter(center: screenCenter, width: r * 2, height: r * 2 * 0.66),
            paint,
          );
        case VfxKind.groundDecal:
          paint.style = PaintingStyle.fill;
          final r = math.max(1.0, el.radius * pixelsPerUnit);
          canvas.drawOval(
            Rect.fromCenter(center: screenCenter, width: r * 2, height: r * 2 * 0.66),
            paint,
          );
        case VfxKind.slashArc:
          paint
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = (el.sizeStart + (el.sizeEnd - el.sizeStart) * progress)
                .clamp(1.0, 32.0);
          final r = math.max(2.0, el.radius * pixelsPerUnit);
          canvas.drawArc(
            Rect.fromCircle(center: screenCenter, radius: r),
            instance.facingAngle - el.spreadRad * 0.5,
            el.spreadRad,
            false,
            paint,
          );
        case VfxKind.beam:
          paint.style = PaintingStyle.fill;
          final halfW = math.max(1.0, (el.sizeStart + (el.sizeEnd - el.sizeStart) * progress) * 0.5);
          canvas.drawRect(
            Rect.fromLTRB(screenCenter.dx - halfW, 0, screenCenter.dx + halfW, screenCenter.dy),
            paint,
          );
        case VfxKind.screenPulse:
          paint.style = PaintingStyle.fill;
          canvas.drawRect(Offset.zero & viewportSize, paint);
        case VfxKind.ribbon:
        case VfxKind.particle:
          paint.style = PaintingStyle.fill;
          final count = reducedMotion ? math.max(1, el.count ~/ 2) : el.count;
          final rng = math.Random(instance.tree.seed ^ el.id.hashCode);
          final size = (el.sizeStart + (el.sizeEnd - el.sizeStart) * progress).clamp(0.5, 48.0);
          for (var i = 0; i < count; i++) {
            final angle = el.shape == VfxShape.cone
                ? instance.facingAngle + (rng.nextDouble() - 0.5) * el.spreadRad
                : rng.nextDouble() * math.pi * 2;
            final dist = (el.radius + el.speed * instance.elapsed) *
                pixelsPerUnit *
                (0.35 + 0.65 * rng.nextDouble());
            final pos = Offset(
              screenCenter.dx + math.cos(angle) * dist,
              screenCenter.dy + math.sin(angle) * dist * 0.66,
            );
            canvas.drawCircle(pos, size, paint);
          }
      }
    }
  }
}
