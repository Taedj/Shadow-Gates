import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'hud_layout_spec.dart';

/// Resolved responsive metrics derived from the viewport size and safe area.
///
/// Circle sizes scale primarily by viewport height (matching the 1536 x 698
/// reference frame) and are clamped so short phones and tablets both remain
/// legible. Touch targets never drop below [HudLayoutSpec.minTouchTarget].
class HudLayoutMetrics {
  HudLayoutMetrics._({
    required this.size,
    required this.safePadding,
    required this.margin,
    required this.gap,
    required this.unit,
    required this.minimapDiameter,
    required this.joystickDiameter,
    required this.primaryDiameter,
    required this.secondaryDiameter,
    required this.shortcutDiameter,
    required this.utilityDiameter,
    required this.portraitDiameter,
    required this.statusPanelWidth,
    required this.statusPanelHeight,
    required this.regionHeight,
    required this.currencyHeight,
    required this.questPillHeight,
    required this.primaryHitSize,
    required this.secondaryHitSize,
    required this.shortcutHitSize,
    required this.utilityHitSize,
    required this.joystickRadius,
    required this.joystickDeadZone,
    required this.radialInnerRadius,
    required this.radialOuterRadius,
  });

  factory HudLayoutMetrics.resolve({
    required Size size,
    required EdgeInsets safePadding,
  }) {
    final width = math.max(0.0, size.width);
    final height = math.max(0.0, size.height);
    final h = height;
    final w = width;

    double clamped(double value, double minValue, double maxValue) =>
        value.clamp(minValue, maxValue).toDouble();

    final unit = clamped(h / 390.0, 0.85, 1.35);
    final margin = clamped(h * 0.018, 6, 16);
    final gap = clamped(h * 0.012, 3, 8);

    final minimapDiameter = clamped(
      h * HudLayoutSpec.minimapDiameterRatio,
      HudLayoutSpec.minimapMin,
      HudLayoutSpec.minimapMax,
    );
    final joystickDiameter = clamped(
      h * HudLayoutSpec.joystickDiameterRatio,
      HudLayoutSpec.joystickMin,
      HudLayoutSpec.joystickMax,
    );
    final primaryDiameter = clamped(
      h * HudLayoutSpec.primaryDiameterRatio,
      HudLayoutSpec.primaryMin,
      HudLayoutSpec.primaryMax,
    );
    final secondaryDiameter = clamped(
      h * HudLayoutSpec.secondaryDiameterRatio,
      HudLayoutSpec.secondaryMin,
      HudLayoutSpec.secondaryMax,
    );
    final shortcutDiameter = clamped(
      h * HudLayoutSpec.shortcutDiameterRatio,
      HudLayoutSpec.shortcutMin,
      HudLayoutSpec.shortcutMax,
    );
    final utilityDiameter = clamped(
      h * HudLayoutSpec.utilityDiameterRatio,
      HudLayoutSpec.utilityMin,
      HudLayoutSpec.utilityMax,
    );
    final portraitDiameter = clamped(
      h * HudLayoutSpec.portraitDiameterRatio,
      HudLayoutSpec.portraitMin,
      HudLayoutSpec.portraitMax,
    );
    final statusPanelWidth = clamped(
      h * HudLayoutSpec.statusPanelWidthRatio,
      HudLayoutSpec.statusPanelWidthMin,
      HudLayoutSpec.statusPanelWidthMax,
    );
    final statusPanelHeight = clamped(
      h * HudLayoutSpec.statusPanelHeightRatio,
      HudLayoutSpec.statusPanelHeightMin,
      HudLayoutSpec.statusPanelHeightMax,
    );
    final regionHeight = clamped(
      h * HudLayoutSpec.regionHeightRatio,
      HudLayoutSpec.regionHeightMin,
      HudLayoutSpec.regionHeightMax,
    );
    final currencyHeight = clamped(
      h * HudLayoutSpec.currencyHeightRatio,
      HudLayoutSpec.currencyHeightMin,
      HudLayoutSpec.currencyHeightMax,
    );
    final questPillHeight = clamped(
      h * HudLayoutSpec.questPillHeightRatio,
      HudLayoutSpec.questPillHeightMin,
      HudLayoutSpec.questPillHeightMax,
    );

    final minTouch = HudLayoutSpec.minTouchTarget;
    final primaryHitSize = math.max(primaryDiameter, minTouch).toDouble();
    final secondaryHitSize = math.max(secondaryDiameter, minTouch).toDouble();
    final shortcutHitSize = math.max(shortcutDiameter, minTouch).toDouble();
    final utilityHitSize = math.max(utilityDiameter, minTouch).toDouble();

    final joystickRadius = joystickDiameter / 2;
    final joystickDeadZone = clamped(joystickDiameter * 0.09, 6, 12);

    // Circular hitboxes on two fanned arcs (inner: 180/225/270 degrees,
    // outer: 180/210/240/270 degrees). Keeping circles disjoint avoids
    // overlapping touch targets while remaining compact on short phones.
    final primaryHitRadius = primaryHitSize / 2;
    final secondaryHitRadius = secondaryHitSize / 2;
    const innerAngleStep = 45.0;
    const outerAngleStep = 30.0;
    final innerContain =
        primaryHitRadius + secondaryHitRadius + gap;
    final innerAngular =
        (secondaryHitSize + gap) /
        (2 * math.sin(innerAngleStep * math.pi / 360));
    final radialInnerRadius =
        math.max(innerContain, innerAngular).toDouble();
    final outerContain =
        radialInnerRadius + secondaryHitSize + gap;
    final outerAngular =
        (secondaryHitSize + gap) /
        (2 * math.sin(outerAngleStep * math.pi / 360));
    final radialOuterRadius =
        math.max(outerContain, outerAngular).toDouble();

    return HudLayoutMetrics._(
      size: Size(w, h),
      safePadding: safePadding,
      margin: margin,
      gap: gap,
      unit: unit,
      minimapDiameter: minimapDiameter,
      joystickDiameter: joystickDiameter,
      primaryDiameter: primaryDiameter,
      secondaryDiameter: secondaryDiameter,
      shortcutDiameter: shortcutDiameter,
      utilityDiameter: utilityDiameter,
      portraitDiameter: portraitDiameter,
      statusPanelWidth: statusPanelWidth,
      statusPanelHeight: statusPanelHeight,
      regionHeight: regionHeight,
      currencyHeight: currencyHeight,
      questPillHeight: questPillHeight,
      primaryHitSize: primaryHitSize,
      secondaryHitSize: secondaryHitSize,
      shortcutHitSize: shortcutHitSize,
      utilityHitSize: utilityHitSize,
      joystickRadius: joystickRadius,
      joystickDeadZone: joystickDeadZone,
      radialInnerRadius: radialInnerRadius,
      radialOuterRadius: radialOuterRadius,
    );
  }

  final Size size;
  final EdgeInsets safePadding;
  final double margin;
  final double gap;

  /// Responsive typography scale (390dp-height reference, clamped).
  final double unit;

  final double minimapDiameter;
  final double joystickDiameter;
  final double primaryDiameter;
  final double secondaryDiameter;
  final double shortcutDiameter;
  final double utilityDiameter;
  final double portraitDiameter;
  final double statusPanelWidth;
  final double statusPanelHeight;
  final double regionHeight;
  final double currencyHeight;
  final double questPillHeight;

  final double primaryHitSize;
  final double secondaryHitSize;
  final double shortcutHitSize;
  final double utilityHitSize;

  final double joystickRadius;
  final double joystickDeadZone;
  final double radialInnerRadius;
  final double radialOuterRadius;

  double get portraitOverlap =>
      portraitDiameter * HudLayoutSpec.portraitOverlapFraction;

  double get primaryHitRadius => primaryHitSize / 2;
  double get secondaryHitRadius => secondaryHitSize / 2;
  double get shortcutHitRadius => shortcutHitSize / 2;
  double get utilityHitRadius => utilityHitSize / 2;
  double get joystickHitRadius => joystickDiameter / 2;

  /// Scales a 390dp-reference font size to the current viewport height.
  double sp(double referenceSize) => referenceSize * unit;

  Size get viewport => size;
  double get width => size.width;
  double get height => size.height;
}
