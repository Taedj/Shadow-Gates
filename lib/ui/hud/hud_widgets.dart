import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/models/engine_config.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout_spec.dart';

/// Circular hit testing for HUD controls. The render box participates in hit
/// testing only inside its circle so adjacent radial controls never overlap.
class HudCircularHitBox extends SingleChildRenderObjectWidget {
  const HudCircularHitBox({
    super.key,
    required this.radius,
    required super.child,
  });

  final double radius;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderHudCircularHitBox(radius);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderHudCircularHitBox renderObject,
  ) {
    renderObject.radius = radius;
  }
}

class RenderHudCircularHitBox extends RenderProxyBox {
  RenderHudCircularHitBox(this.radius);

  double radius;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if ((position - size.center(Offset.zero)).distance > radius) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}

/// Responsive rounded stat bar bound directly to a 0..1 ratio.
class HudStatBar extends StatelessWidget {
  const HudStatBar({
    super.key,
    required this.ratio,
    required this.fillColor,
    required this.backColor,
    required this.height,
    this.borderColor,
  });

  final double ratio;
  final Color fillColor;
  final Color backColor;
  final double height;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final clamped = ratio.isFinite ? ratio.clamp(0.0, 1.0).toDouble() : 0.0;
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: backColor,
          borderRadius: BorderRadius.circular(height / 2),
          border: borderColor == null
              ? null
              : Border.all(color: borderColor!, width: 0.6),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: clamped,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      fillColor.withValues(alpha: 0.72),
                      fillColor,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HudGlassPanel extends StatelessWidget {
  const HudGlassPanel({
    super.key,
    required this.child,
    this.accent = SgTokens.spectralCyan,
    this.borderRadius = 12,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final Color accent;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: SgTokens.midnight,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: accent.withValues(alpha: 0.55),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// Reusable circular HUD action button used by the radial cluster and the
/// top-left shortcuts. Geometry is passed in by [HudLayout]; this widget only
/// renders visuals and state (normal/pressed/disabled/selected/cooldown/
/// notification/contextually unavailable).
class HudCircleButton extends StatefulWidget {
  const HudCircleButton({
    super.key,
    required this.actionId,
    required this.label,
    required this.hitSize,
    required this.visualSize,
    required this.onTap,
    this.iconAssetId,
    this.child,
    this.accent = SgTokens.spectralCyan,
    this.enabled = true,
    this.selected = false,
    this.cooldown = 0,
    this.cooldownMax = 1,
    this.notification = false,
    this.tooltip,
    this.isPrimary = false,
    this.frameAssetId = HudLayoutSpec.assetSecondaryFrame,
    this.fontScale = 1,
    this.semanticValue,
    this.showLabel = true,
  });

  final String actionId;
  final String label;
  final double hitSize;
  final double visualSize;
  final VoidCallback? onTap;
  final String? iconAssetId;
  final Widget? child;
  final Color accent;
  final bool enabled;
  final bool selected;
  final double cooldown;
  final double cooldownMax;
  final bool notification;
  final String? tooltip;
  final bool isPrimary;
  final String frameAssetId;
  final double fontScale;
  final String? semanticValue;
  final bool showLabel;

  bool get onCooldown => cooldown > 0;
  bool get interactive => enabled && onTap != null && !onCooldown;
  bool get disabled => !interactive;

  @override
  State<HudCircleButton> createState() => _HudCircleButtonState();
}

class _HudCircleButtonState extends State<HudCircleButton> {
  bool _pressed = false;
  int? _activePointer;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    if (mounted) setState(() => _pressed = value);
  }

  @override
  void didUpdateWidget(covariant HudCircleButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.actionId != widget.actionId || !widget.interactive) {
      _pressed = false;
      _activePointer = null;
    }
  }

  void _handlePointerDown(PointerDownEvent e) {
    if (!mounted || !widget.interactive || _activePointer != null) return;
    _activePointer = e.pointer;
    _setPressed(true);
    // Fire immediately on touch-down so simultaneous joystick + skill taps
    // respond instantaneously without waiting for lift or gesture arenas.
    widget.onTap?.call();
  }

  void _handlePointerEnd(PointerEvent e) {
    if (_activePointer != e.pointer) return;
    _activePointer = null;
    _setPressed(false);
  }

  @override
  Widget build(BuildContext context) {
    final interactive = widget.interactive;
    final onCooldown = widget.onCooldown;
    final accent = switch (EngineConfig.active?.hudTheme) {
      HudTheme.frost => const Color(0xFF7DEBFF),
      HudTheme.ember => const Color(0xFFFFBA76),
      _ => widget.accent,
    };
    final visual = widget.visualSize;
    final borderColor = !interactive
        ? SgTokens.disabled.withValues(alpha: 0.55)
        : (widget.selected || widget.notification
            ? accent
            : accent.withValues(alpha: 0.72));

    Widget face = widget.child ?? _buildDefaultFace(context, interactive);
    if (onCooldown) {
      face = Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          Opacity(opacity: 0.35, child: face),
          Center(
            child: Text(
              ((widget.cooldown * 10).ceil() / 10).toStringAsFixed(1),
              maxLines: 1,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: SgTokens.parchment,
                fontSize: math.max(9.0, 11.0 * widget.fontScale),
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
              ),
            ),
          ),
        ],
      );
    }

    Widget circle = Container(
      width: visual,
      height: visual,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.selected
            ? accent.withValues(alpha: 0.22)
            : null,
        gradient: widget.selected
            ? null
            : RadialGradient(
                center: const Alignment(-0.25, -0.35),
                radius: 0.95,
                colors: !interactive
                    ? [
                        SgTokens.slate.withValues(alpha: 0.78),
                        SgTokens.obsidian.withValues(alpha: 0.92),
                      ]
                    : [
                        accent.withValues(alpha: 0.26),
                        SgTokens.abyss.withValues(alpha: 0.94),
                        SgTokens.obsidian.withValues(alpha: 0.98),
                      ],
              ),
        border: Border.all(
          color: borderColor,
          width: widget.isPrimary ? 2.0 : 1.4,
        ),
        boxShadow: interactive
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: widget.selected ? 0.42 : 0.22),
                  blurRadius: widget.isPrimary ? 9 : 5,
                  spreadRadius: widget.selected ? 0.6 : 0,
                ),
              ]
            : null,
      ),
      child: ClipOval(
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            // Inner hairline for a restrained layered metal feel.
            DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.08),
                  width: 0.8,
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(visual * (widget.isPrimary ? 0.10 : 0.12)),
              child: face,
            ),
            if (onCooldown)
              CustomPaint(
                painter: _CooldownArcPainter(
                  progress: (widget.cooldown / widget.cooldownMax)
                      .clamp(0.0, 1.0)
                      .toDouble(),
                  color: accent,
                ),
              ),
            if (widget.notification)
              Positioned(
                top: visual * 0.06,
                right: visual * 0.06,
                child: Container(
                  key: Key('hud_notify_${widget.actionId}'),
                  width: math.max(7, visual * 0.18),
                  height: math.max(7, visual * 0.18),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: SgTokens.bloodRed,
                    border: Border.all(
                      color: SgTokens.obsidian,
                      width: 1,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Color(0x99EF4444), blurRadius: 4),
                    ],
                  ),
                ),
              ),
            if (widget.selected)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: accent.withValues(alpha: 0.9),
                    width: 1,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (SgHudAssets.hasOverride(widget.frameAssetId)) {
      circle = SizedBox.square(
        dimension: visual,
        child: Stack(
          alignment: Alignment.center,
          fit: StackFit.expand,
          children: [
            SgHudAssets.resolve(
              context,
              widget.frameAssetId,
              size: visual,
              accent: accent,
              child: circle,
            ),
          ],
        ),
      );
    }

    final content = Semantics(
      button: true,
      enabled: interactive,
      onTap: interactive ? widget.onTap : null,
      selected: widget.selected,
      label: widget.tooltip ?? widget.label,
      value: widget.semanticValue,
      child: HudCircularHitBox(
        radius: widget.hitSize / 2,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _handlePointerDown,
          onPointerUp: _handlePointerEnd,
          onPointerCancel: _handlePointerEnd,
          child: SizedBox.square(
            dimension: widget.hitSize,
            child: Center(
              child: AnimatedScale(
                scale: _pressed ? 0.92 : 1.0,
                duration: const Duration(milliseconds: 90),
                curve: Curves.easeOut,
                child: Opacity(
                  opacity: interactive || widget.selected ? 1.0 : 0.58,
                  child: circle,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final tooltip = widget.tooltip;
    if (tooltip == null || tooltip.isEmpty) return content;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 450),
      child: content,
    );
  }

  Widget _buildDefaultFace(BuildContext context, bool interactive) {
    final visual = widget.visualSize;
    final iconSize = visual * (widget.isPrimary ? 0.34 : 0.40);
    final labelSize = widget.isPrimary
        ? math.max(8.5, 10.2 * widget.fontScale)
        : math.max(6.2, 7.2 * widget.fontScale);
    final color = !interactive
        ? SgTokens.disabled
        : (widget.selected || widget.notification
            ? widget.accent
            : SgTokens.parchment);

    final icon = widget.iconAssetId == null
        ? null
        : SgHudAssets.resolve(
            context,
            widget.iconAssetId!,
            size: iconSize,
            accent: color,
          );
    final label = Text(
      widget.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: color,
        fontSize: labelSize,
        fontWeight: FontWeight.w900,
        height: 1.05,
        letterSpacing: 0.1,
      ),
    );

    if (icon == null) {
      return Center(child: FittedBox(fit: BoxFit.scaleDown, child: label));
    }
    if (!widget.showLabel) {
      return Center(child: FittedBox(fit: BoxFit.scaleDown, child: icon));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FittedBox(fit: BoxFit.scaleDown, child: icon),
        SizedBox(height: math.max(1, visual * 0.03)),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: visual * 0.82),
              child: label,
            ),
          ),
        ),
      ],
    );
  }
}

class _CooldownArcPainter extends CustomPainter {
  const _CooldownArcPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 1.5;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.88)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, size.shortestSide * 0.055)
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CooldownArcPainter old) =>
      old.progress != progress || old.color != color;
}
