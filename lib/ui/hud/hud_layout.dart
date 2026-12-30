import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../core/models/engine_config.dart';
import 'hud_layout_metrics.dart';
import 'hud_layout_spec.dart';

enum HudRadialRing { inner, outer }

/// One radial action slot resolved in viewport coordinates.
///
/// [rect] is the circular hitbox bounding square (never smaller than the
/// 48dp minimum touch target). [visualRect] is the drawn circle, which may be
/// smaller on short viewports while the hitbox stays accessible.
class HudRadialSlot {
  const HudRadialSlot({
    required this.index,
    required this.ring,
    required this.angleDegrees,
    required this.center,
    required this.hitSize,
    required this.visualSize,
  });

  final int index;
  final HudRadialRing ring;
  final double angleDegrees;
  final Offset center;
  final double hitSize;
  final double visualSize;

  double get hitRadius => hitSize / 2;
  double get visualRadius => visualSize / 2;

  Rect get rect =>
      Rect.fromCenter(center: center, width: hitSize, height: hitSize);
  Rect get visualRect =>
      Rect.fromCenter(center: center, width: visualSize, height: visualSize);
}

/// A resolved interactive hit area used for overlap verification.
class HudHitArea {
  const HudHitArea._({
    required this.name,
    this.center,
    this.radius,
    this.rect,
  });

  const HudHitArea.circle(String name, Offset center, double radius)
      : this._(name: name, center: center, radius: radius);

  const HudHitArea.rect(String name, Rect rect)
      : this._(name: name, rect: rect);

  final String name;
  final Offset? center;
  final double? radius;
  final Rect? rect;

  bool get isCircle => center != null && radius != null;

  bool overlaps(HudHitArea other) {
    if (isCircle && other.isCircle) {
      final distance = (center! - other.center!).distance;
      return distance < radius! + other.radius! - 1e-6;
    }
    if (isCircle && !other.isCircle) {
      return _circleOverlapsRect(center!, radius!, other.rect!);
    }
    if (!isCircle && other.isCircle) {
      return _circleOverlapsRect(other.center!, other.radius!, rect!);
    }
    return rect!.overlaps(other.rect!);
  }

  static bool _circleOverlapsRect(Offset center, double radius, Rect rect) {
    final closest = Offset(
      center.dx.clamp(rect.left, rect.right).toDouble(),
      center.dy.clamp(rect.top, rect.bottom).toDouble(),
    );
    return (center - closest).distance < radius - 1e-6;
  }
}

/// Centralized responsive layout for every HUD zone.
///
/// All positions derive from the viewport size, safe-area padding, and the
/// reference ratios in [HudLayoutSpec]. Gameplay control anchors are never
/// mirrored for RTL; only text direction follows the active locale.
class HudLayout {
  HudLayout._({
    required this.metrics,
    required this.portraitRect,
    required this.statusPanelRect,
    required this.shortcutRects,
    required this.regionPillRect,
    required this.minimapRect,
    required this.settingsRect,
    required this.menuRect,
    required this.currencyStripRect,
    required this.questPillRect,
    required this.questPillTouchRect,
    required this.joystickRect,
    required this.primaryRect,
    required this.radialSlots,
    required this.bossBarRect,
    required this.saveStatusRect,
    required this.statusBannerRect,
    required this.comboRect,
    required this.hubStoryRect,
    required this.menuPopupRect,
  });

  factory HudLayout.resolve({
    required Size size,
    required EdgeInsets safePadding,
    EngineConfig? config,
  }) {
    final metrics = HudLayoutMetrics.resolve(
      size: size,
      safePadding: safePadding,
    );
    final w = metrics.width;
    final h = metrics.height;
    final left = safePadding.left + metrics.margin;
    final right = w - safePadding.right - metrics.margin;
    final top = safePadding.top + metrics.margin;
    final bottom = h - safePadding.bottom - metrics.margin;

    // Top-left: side-by-side portrait + compact status panel (no overlap).
    final portraitRect = Rect.fromLTWH(
      left,
      top,
      metrics.portraitDiameter,
      metrics.portraitDiameter,
    );
    final statusPanelRect = Rect.fromLTWH(
      portraitRect.right + metrics.gap,
      portraitRect.top +
          (metrics.portraitDiameter - metrics.statusPanelHeight) / 2,
      metrics.statusPanelWidth,
      metrics.statusPanelHeight,
    );

    // Three circular shortcuts in a horizontal row under the status cluster.
    final shortcutTop = math.max(
          portraitRect.bottom,
          statusPanelRect.bottom,
        ) +
        metrics.gap;
    final shortcutSpacing = metrics.shortcutHitSize + metrics.gap;
    final shortcutRects = List<Rect>.generate(3, (index) {
      return Rect.fromLTWH(
        left + index * shortcutSpacing,
        shortcutTop,
        metrics.shortcutHitSize,
        metrics.shortcutHitSize,
      );
    });

    // Top-center region / encounter pill.
    final regionPillWidth = (w * 0.26).clamp(130.0, 320.0).toDouble();
    final regionPillRect = Rect.fromLTWH(
      (w - regionPillWidth) / 2,
      top,
      regionPillWidth,
      metrics.regionHeight,
    );

    // Top-right circular minimap, settings gear, three-dot menu + currency.
    final minimapRect = Rect.fromLTWH(
      right - metrics.minimapDiameter,
      top,
      metrics.minimapDiameter,
      metrics.minimapDiameter,
    );
    final utilityTopCenter = top + metrics.utilityHitSize / 2;
    final menuCenter = Offset(
      minimapRect.left - metrics.gap - metrics.utilityHitSize / 2,
      utilityTopCenter,
    );
    final settingsCenter = Offset(
      menuCenter.dx - metrics.utilityHitSize - metrics.gap,
      utilityTopCenter,
    );
    final menuRect = Rect.fromCenter(
      center: menuCenter,
      width: metrics.utilityHitSize,
      height: metrics.utilityHitSize,
    );
    final settingsRect = Rect.fromCenter(
      center: settingsCenter,
      width: metrics.utilityHitSize,
      height: metrics.utilityHitSize,
    );
    final currencyStripRect = Rect.fromLTWH(
      minimapRect.left,
      minimapRect.bottom + metrics.gap,
      minimapRect.width,
      metrics.currencyHeight,
    );

    // Bottom-left joystick, lifted slightly off the extreme bottom edge.
    final joystickBottomLift = (h * 0.045).clamp(14.0, 26.0).toDouble();
    var joystickRect = Rect.fromLTWH(
      left,
      bottom - metrics.joystickDiameter - joystickBottomLift,
      metrics.joystickDiameter,
      metrics.joystickDiameter,
    );

    // Bottom-right asymmetric radial action cluster.
    final primaryCenter = Offset(
      right - metrics.primaryHitSize / 2,
      bottom - metrics.primaryHitSize / 2,
    );
    var primaryRect = Rect.fromCenter(
      center: primaryCenter,
      width: metrics.primaryHitSize,
      height: metrics.primaryHitSize,
    );
    final slots = <HudRadialSlot>[];
    var slotIndex = 0;
    for (final angle in HudLayoutSpec.innerRadialAngles) {
      slots.add(
        HudRadialSlot(
          index: slotIndex++,
          ring: HudRadialRing.inner,
          angleDegrees: angle,
          center: _polar(primaryCenter, metrics.radialInnerRadius, angle),
          hitSize: metrics.secondaryHitSize,
          visualSize: metrics.secondaryDiameter,
        ),
      );
    }
    for (final angle in HudLayoutSpec.outerRadialAngles) {
      slots.add(
        HudRadialSlot(
          index: slotIndex++,
          ring: HudRadialRing.outer,
          angleDegrees: angle,
          center: _polar(primaryCenter, metrics.radialOuterRadius, angle),
          hitSize: metrics.secondaryHitSize,
          visualSize: metrics.secondaryDiameter,
        ),
      );
    }

    // Bottom-center quest pill, constrained between joystick and cluster.
    final clusterLeft = primaryCenter.dx -
        metrics.radialOuterRadius -
        metrics.secondaryHitSize / 2;
    final availableForPill =
        clusterLeft - joystickRect.right - metrics.gap * 2;
    final desiredPillWidth = (w * 0.27).clamp(170.0, 380.0).toDouble();
    final pillWidth = math.max(
      80.0,
      math.min(desiredPillWidth, availableForPill),
    );
    final questPillRect = Rect.fromLTWH(
      (w - pillWidth) / 2,
      bottom - metrics.questPillHeight,
      pillWidth,
      metrics.questPillHeight,
    );
    // Interactive touch height is at least 48dp, clamped to the viewport,
    // anchored to the pill bottom so it stays inside the safe area.
    final questTouchHeight = math.max(
      metrics.questPillHeight,
      HudLayoutSpec.minTouchTarget,
    );
    final questTouchTop =
        (questPillRect.bottom - questTouchHeight)
            .clamp(0.0, math.max(0.0, h - questTouchHeight))
            .toDouble();
    final questPillTouchRect = Rect.fromLTWH(
      questPillRect.left,
      questTouchTop,
      questPillRect.width,
      questTouchHeight,
    );

    // Boss bar / save status / banner / combo / hub story / quick menu zones.
    final bossBarWidth = (w * 0.30).clamp(190.0, 360.0).toDouble();
    final bossBarRect = Rect.fromLTWH(
      (w - bossBarWidth) / 2,
      regionPillRect.bottom + metrics.gap * 0.8,
      bossBarWidth,
      (metrics.regionHeight * 0.96).clamp(22.0, 34.0).toDouble(),
    );
    final saveStatusWidth = (w * 0.40).clamp(180.0, 320.0).toDouble();
    final saveStatusRect = Rect.fromLTWH(
      (w - saveStatusWidth) / 2,
      bossBarRect.bottom + metrics.gap * 0.7,
      saveStatusWidth,
      (metrics.regionHeight * 0.9).clamp(22.0, 30.0).toDouble(),
    );
    final statusBannerWidth = (w * 0.42).clamp(180.0, 460.0).toDouble();
    final statusBannerHeight =
        (metrics.regionHeight * 0.86).clamp(20.0, 30.0).toDouble();
    final statusBannerRect = Rect.fromLTWH(
      (w - statusBannerWidth) / 2,
      saveStatusRect.bottom + metrics.gap,
      statusBannerWidth,
      statusBannerHeight,
    );
    final comboRect = Rect.fromLTWH(
      right - 130.0,
      currencyStripRect.bottom + metrics.gap,
      130.0,
      (metrics.regionHeight * 1.1).clamp(24.0, 38.0).toDouble(),
    );

    final storyAvailable = math.max(
      0.0,
      clusterLeft - joystickRect.right - metrics.gap * 2,
    );
    final storyWidth = math.max(
      0.0,
      math.min((w * 0.5).clamp(140.0, 560.0).toDouble(), storyAvailable),
    );
    final storyCenterX = (joystickRect.right + clusterLeft) / 2;
    final storyHeight =
        (metrics.regionHeight * 0.86).clamp(20.0, 28.0).toDouble();
    var hubStoryRect = Rect.fromLTWH(
      storyCenterX - storyWidth / 2,
      questPillTouchRect.top - metrics.gap - storyHeight,
      storyWidth,
      storyHeight,
    );

    final popupWidth = (w * 0.21).clamp(146.0, 200.0).toDouble();
    final popupItemHeight = (h * 0.10).clamp(36.0, 44.0).toDouble();
    final popupHeight = popupItemHeight * 5 + 10.0;
    final popupTop = math.max(
      settingsRect.bottom,
      menuRect.bottom,
    ) + metrics.gap;
    final menuPopupRect = Rect.fromLTWH(
      (menuRect.right - popupWidth).clamp(0.0, math.max(0.0, w - popupWidth)),
      popupTop,
      popupWidth,
      popupHeight,
    );

    if (config != null && config.hudAnchors.isNotEmpty) {
      final order = EngineConfig.secondaryActions;
      final secondary = config.hudPreset == 'reversed' ? order.reversed.toList() : order;
      final controls = {
        'joystick': joystickRect,
        'primary': primaryRect,
        for (final slot in slots) secondary[slot.index]: slot.rect,
      };
      final safe = Rect.fromLTRB(left, top, right, bottom);
      final reserved = [
        portraitRect, statusPanelRect, ...shortcutRects, regionPillRect,
        minimapRect, settingsRect, menuRect, currencyStripRect, questPillTouchRect,
        bossBarRect, saveStatusRect, statusBannerRect, comboRect,
      ];
      if (_placeAnchors(controls, config.hudAnchors, safe, reserved)) {
        joystickRect = controls['joystick']!;
        primaryRect = controls['primary']!;
        // The hub clue can take the larger free span beside a moved control.
        for (final name in config.hudAnchors.keys) {
          final occupied = controls[name]!.inflate(metrics.gap);
          if (!occupied.overlaps(hubStoryRect)) continue;
          final free = occupied.center.dx < hubStoryRect.center.dx
              ? Rect.fromLTRB(occupied.right, hubStoryRect.top, hubStoryRect.right, hubStoryRect.bottom)
              : Rect.fromLTRB(hubStoryRect.left, hubStoryRect.top, occupied.left, hubStoryRect.bottom);
          hubStoryRect = free.width >= 80 ? free : Rect.zero;
        }
        for (var i = 0; i < slots.length; i++) {
          final slot = slots[i];
          slots[i] = HudRadialSlot(
            index: i, ring: slot.ring, angleDegrees: slot.angleDegrees,
            center: controls[secondary[i]]!.center,
            hitSize: slot.hitSize, visualSize: slot.visualSize,
          );
        }
      }
    }

    return HudLayout._(
      metrics: metrics,
      portraitRect: portraitRect,
      statusPanelRect: statusPanelRect,
      shortcutRects: List.unmodifiable(shortcutRects),
      regionPillRect: regionPillRect,
      minimapRect: minimapRect,
      settingsRect: settingsRect,
      menuRect: menuRect,
      currencyStripRect: currencyStripRect,
      questPillRect: questPillRect,
      questPillTouchRect: questPillTouchRect,
      joystickRect: joystickRect,
      primaryRect: primaryRect,
      radialSlots: List.unmodifiable(slots),
      bossBarRect: bossBarRect,
      saveStatusRect: saveStatusRect,
      statusBannerRect: statusBannerRect,
      comboRect: comboRect,
      hubStoryRect: hubStoryRect,
      menuPopupRect: menuPopupRect,
    );
  }

  // Resolve all moves together so a pair of actions can exchange places.
  // The caller retains the complete default layout if any move is unsafe.
  static bool _placeAnchors(
    Map<String, Rect> controls,
    Map<String, (double, double)> anchors,
    Rect safe,
    List<Rect> reserved,
  ) {
    for (final entry in anchors.entries) {
      final rect = controls[entry.key]!;
      final area = safe.deflate(rect.width / 2);
      if (area.isEmpty) return false;
      final (x, y) = entry.value;
      controls[entry.key] = Rect.fromCenter(
        center: Offset(area.left + x * area.width, area.top + y * area.height),
        width: rect.width, height: rect.height,
      );
    }
    for (final name in anchors.keys) {
      final rect = controls[name]!;
      final hit = HudHitArea.circle(name, rect.center, rect.width / 2);
      if (reserved.any((region) => hit.overlaps(HudHitArea.rect('reserved', region)))) return false;
      for (final other in controls.entries) {
        if (other.key != name && hit.overlaps(HudHitArea.circle(
            other.key, other.value.center, other.value.width / 2))) {
          return false;
        }
      }
    }
    return true;
  }

  static Offset _polar(Offset origin, double radius, double angleDegrees) {
    final radians = angleDegrees * math.pi / 180.0;
    return origin +
        Offset(math.cos(radians) * radius, math.sin(radians) * radius);
  }

  final HudLayoutMetrics metrics;
  final Rect portraitRect;
  final Rect statusPanelRect;
  final List<Rect> shortcutRects;
  final Rect regionPillRect;
  final Rect minimapRect;
  final Rect settingsRect;
  final Rect menuRect;
  final Rect currencyStripRect;
  final Rect questPillRect;
  final Rect questPillTouchRect;
  final Rect joystickRect;
  final Rect primaryRect;
  final List<HudRadialSlot> radialSlots;
  final Rect bossBarRect;
  final Rect saveStatusRect;
  final Rect statusBannerRect;
  final Rect comboRect;
  final Rect hubStoryRect;
  final Rect menuPopupRect;

  Size get size => metrics.size;
  EdgeInsets get safePadding => metrics.safePadding;

  double get questPillWidth => questPillRect.width;

  /// Every interactive hit area (circular controls and the quest pill).
  /// Note: Language / Debug / Pause shortcuts live inside Settings now.
  List<HudHitArea> get hitAreas => [
        HudHitArea.circle(
          'settings',
          settingsRect.center,
          metrics.utilityHitRadius,
        ),
        HudHitArea.circle('menu', menuRect.center, metrics.utilityHitRadius),
        HudHitArea.circle(
          'joystick',
          joystickRect.center,
          metrics.joystickHitRadius,
        ),
        HudHitArea.circle(
          'primary_action',
          primaryRect.center,
          metrics.primaryHitRadius,
        ),
        for (final slot in radialSlots)
          HudHitArea.circle(
            'radial_${slot.index}',
            slot.center,
            slot.hitRadius,
          ),
        HudHitArea.rect('quest_pill', questPillTouchRect),
      ];

  /// Returns readable pair labels for any overlapping interactive hit areas.
  List<String> overlappingHitAreas() {
    final areas = hitAreas;
    final overlaps = <String>[];
    for (var i = 0; i < areas.length; i++) {
      for (var j = i + 1; j < areas.length; j++) {
        if (areas[i].overlaps(areas[j])) {
          overlaps.add('${areas[i].name} x ${areas[j].name}');
        }
      }
    }
    return overlaps;
  }
}
