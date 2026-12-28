import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'design_system.dart';

class SgJoystickOutput {
  const SgJoystickOutput({required this.dx, required this.dy});
  final double dx;
  final double dy;
}

SgJoystickOutput normalizeJoystick(Offset delta, double radius, double deadZone) {
  final len = delta.distance;
  if (!len.isFinite || len <= math.max(0, deadZone) || radius <= deadZone) {
    return const SgJoystickOutput(dx: 0, dy: 0);
  }
  final scale = ((len - deadZone) / (radius - deadZone)).clamp(0.0, 1.0);
  return SgJoystickOutput(dx: delta.dx / len * scale, dy: delta.dy / len * scale);
}

class SgJoystick extends StatefulWidget {
  const SgJoystick({
    super.key,
    required this.onChanged,
    this.radius = 48,
    this.deadZone = 8,
    this.accent = SgTokens.spectralCyan,
  });

  final ValueChanged<SgJoystickOutput> onChanged;
  final double radius;
  final double deadZone;
  final Color accent;

  @override
  State<SgJoystick> createState() => _SgJoystickState();
}

class _SgJoystickState extends State<SgJoystick> {
  Offset _delta = Offset.zero;
  int? _pointer;

  void _attachGlobalRoute(int pointer) {
    GestureBinding.instance.pointerRouter.addRoute(pointer, _handleGlobalPointer);
  }

  void _detachGlobalRoute(int pointer) {
    GestureBinding.instance.pointerRouter.removeRoute(pointer, _handleGlobalPointer);
  }

  void _handleGlobalPointer(PointerEvent e) {
    if (!mounted) return;
    if (e.pointer != _pointer) return;
    if (e is PointerUpEvent || e is PointerCancelEvent) {
      _reset();
    }
  }

  void _handlePointer(PointerEvent e, Size size) {
    // A held pointer can still deliver events after its hit target is removed.
    if (!mounted) return;
    if (_pointer != null && e.pointer != _pointer) return;
    if (e is PointerDownEvent) {
      _pointer = e.pointer;
      _attachGlobalRoute(e.pointer);
      _update(e.localPosition, size);
    } else if (e is PointerMoveEvent) {
      if (_pointer == e.pointer) _update(e.localPosition, size);
    } else if (e is PointerUpEvent || e is PointerCancelEvent) {
      if (_pointer == e.pointer) _reset();
    }
  }

  void _update(Offset local, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final delta = local - center;
    final out = normalizeJoystick(delta, widget.radius, widget.deadZone);
    widget.onChanged(out);
    setState(() => _delta = delta);
  }

  void _reset() {
    final active = _pointer;
    _pointer = null;
    if (active != null) {
      _detachGlobalRoute(active);
    }
    widget.onChanged(const SgJoystickOutput(dx: 0, dy: 0));
    if (mounted) setState(() => _delta = Offset.zero);
  }

  @override
  void dispose() {
    final active = _pointer;
    _pointer = null;
    if (active != null) {
      _detachGlobalRoute(active);
      widget.onChanged(const SgJoystickOutput(dx: 0, dy: 0));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _handlePointer(e, size),
          onPointerMove: (e) => _handlePointer(e, size),
          onPointerUp: (e) => _handlePointer(e, size),
          onPointerCancel: (e) => _handlePointer(e, size),
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _JoystickPainter(
                  delta: _delta,
                  radius: widget.radius,
                  active: _pointer != null,
                  accent: widget.accent,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _JoystickPainter extends CustomPainter {
  _JoystickPainter({
    required this.delta,
    required this.radius,
    required this.active,
    required this.accent,
  });

  final Offset delta;
  final double radius;
  final bool active;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = math.min(size.width, size.height) / 2;
    if (outer <= 0) return;

    // Layered night-glass base disc.
    final baseRect = Rect.fromCircle(center: center, radius: outer - 1);
    canvas.drawCircle(
      center,
      outer - 1,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.25, -0.35),
          radius: 0.95,
          colors: [
            accent.withValues(alpha: active ? 0.26 : 0.16),
            SgTokens.abyss.withValues(alpha: 0.88),
            SgTokens.obsidian.withValues(alpha: 0.94),
          ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(baseRect),
    );

    // Restrained hairline rings.
    canvas.drawCircle(
      center,
      outer - 1.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, outer * 0.034)
        ..color = accent.withValues(alpha: active ? 0.88 : 0.58),
    );
    canvas.drawCircle(
      center,
      outer * 0.72,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = SgTokens.silver.withValues(alpha: 0.16),
    );
    canvas.drawCircle(
      center,
      outer * 0.34,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = accent.withValues(alpha: 0.22),
    );

    // Four cardinal ticks for orientation.
    final tickPaint = Paint()
      ..strokeWidth = math.max(1.0, outer * 0.026)
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: active ? 0.85 : 0.48);
    for (var i = 0; i < 4; i++) {
      final angle = i * math.pi / 2;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + dir * (outer * 0.80),
        center + dir * (outer * 0.92),
        tickPaint,
      );
    }

    final distance = delta.distance;
    final clamped = distance > radius ? delta * (radius / distance) : delta;
    final knobCenter = center + clamped;
    final knobRadius = outer * 0.34;
    final knobRect = Rect.fromCircle(center: knobCenter, radius: knobRadius);

    if (active) {
      canvas.drawCircle(
        knobCenter,
        knobRadius * 1.42,
        Paint()..color = accent.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        knobCenter,
        knobRadius * 1.18,
        Paint()..color = accent.withValues(alpha: 0.20),
      );
    }

    canvas.drawCircle(
      knobCenter,
      knobRadius,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.4),
          radius: 0.95,
          colors: active
              ? [
                  SgTokens.parchment.withValues(alpha: 0.96),
                  accent.withValues(alpha: 0.82),
                  SgTokens.abyss,
                ]
              : [
                  SgTokens.parchment.withValues(alpha: 0.82),
                  SgTokens.silver.withValues(alpha: 0.58),
                  SgTokens.slate,
                ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(knobRect),
    );
    canvas.drawCircle(
      knobCenter,
      knobRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = active
            ? SgTokens.parchment.withValues(alpha: 0.9)
            : SgTokens.hairline,
    );
    // Tiny inner highlight on the knob.
    canvas.drawCircle(
      knobCenter - Offset(knobRadius * 0.28, knobRadius * 0.30),
      knobRadius * 0.28,
      Paint()..color = Colors.white.withValues(alpha: active ? 0.34 : 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter old) =>
      old.delta != delta ||
      old.radius != radius ||
      old.active != active ||
      old.accent != accent;
}
