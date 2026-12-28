import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../engine/game_controller.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';
import 'hud_minimap.dart';
import 'hud_widgets.dart';

class HudMinimapZone extends StatelessWidget {
  const HudMinimapZone({
    super.key,
    required this.controller,
    required this.layout,
    this.onOpenMap,
  });

  final GameController controller;
  final HudLayout layout;
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final rect = layout.minimapRect;
    final preview = SizedBox.fromSize(
      key: const Key('hud_minimap'),
      size: rect.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          HudMinimap(controller: controller, diameter: rect.width),
          if (SgHudAssets.hasOverride(HudLayoutSpec.assetMinimapFrame))
            SgHudAssets.resolve(
              context,
              HudLayoutSpec.assetMinimapFrame,
              size: rect.width,
              accent: SgTokens.spectralCyan,
            ),
        ],
      ),
    );
    final open = onOpenMap;
    if (open == null) return preview;
    final label = AppLocale.t('map_open');
    return Semantics(
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: open,
          child: preview,
        ),
      ),
    );
  }
}

class HudSettingsButton extends StatelessWidget {
  const HudSettingsButton({
    super.key,
    required this.layout,
    required this.onOpenSettings,
  });

  final HudLayout layout;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final metrics = layout.metrics;
    return HudCircleButton(
      key: const Key('hud_settings'),
      actionId: 'settings',
      label: AppLocale.t('tt_settings'),
      tooltip: AppLocale.t('tt_settings'),
      iconAssetId: HudLayoutSpec.assetIconSettings,
      hitSize: metrics.utilityHitSize,
      visualSize: metrics.utilityDiameter,
      fontScale: metrics.unit,
      accent: SgTokens.spectralCyan,
      showLabel: false,
      onTap: onOpenSettings,
    );
  }
}

class HudMenuButton extends StatelessWidget {
  const HudMenuButton({
    super.key,
    required this.layout,
    required this.menuOpen,
    required this.onToggleMenu,
    this.notification = false,
  });

  final HudLayout layout;
  final bool menuOpen;
  final VoidCallback onToggleMenu;
  final bool notification;

  @override
  Widget build(BuildContext context) {
    final metrics = layout.metrics;
    return HudCircleButton(
      key: const Key('hud_menu'),
      actionId: 'menu',
      label: AppLocale.t('tt_hud_menu'),
      tooltip: AppLocale.t('tt_hud_menu'),
      iconAssetId: HudLayoutSpec.assetIconMenu,
      hitSize: metrics.utilityHitSize,
      visualSize: metrics.utilityDiameter,
      fontScale: metrics.unit,
      accent: SgTokens.emberGold,
      showLabel: false,
      selected: menuOpen,
      notification: notification,
      onTap: onToggleMenu,
    );
  }
}

/// Compact currency strip directly below the minimap, bound to real economy.
class HudCurrencyStrip extends StatelessWidget {
  const HudCurrencyStrip({
    super.key,
    required this.controller,
    required this.layout,
  });

  final GameController controller;
  final HudLayout layout;

  @override
  Widget build(BuildContext context) {
    final eco = controller.sim.economy;
    final metrics = layout.metrics;
    final rect = layout.currencyStripRect;
    final iconSize = math.max(7.5, rect.height * 0.48);
    final fontSize = math.max(7.4, metrics.sp(8.6));

    Widget entry(
      String keyName,
      String assetId,
      Color color,
      int value,
    ) {
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1.5),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SgHudAssets.resolve(
                  context,
                  assetId,
                  size: iconSize,
                  accent: color,
                ),
                SizedBox(width: math.max(1, rect.height * 0.06)),
                Text(
                  '$value',
                  key: Key('hud_currency_$keyName'),
                  maxLines: 1,
                  style: TextStyle(
                    color: SgTokens.parchment,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox.fromSize(
      key: const Key('hud_currency_strip'),
      size: rect.size,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: SgTokens.midnight,
          borderRadius: BorderRadius.circular(rect.height * 0.36),
          border: Border.all(
            color: SgTokens.silver.withValues(alpha: 0.28),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            entry(
              'silver',
              HudLayoutSpec.assetCurrencySilver,
              SgTokens.silver,
              eco.silver,
            ),
            entry(
              'gold',
              HudLayoutSpec.assetCurrencyGold,
              SgTokens.emberGold,
              eco.gold,
            ),
            entry(
              'crystals',
              HudLayoutSpec.assetCurrencyCrystals,
              SgTokens.manaCyan,
              eco.manaCrystals,
            ),
            entry(
              'keys',
              HudLayoutSpec.assetCurrencyKeys,
              SgTokens.arcaneViolet,
              eco.gateKeys,
            ),
          ],
        ),
      ),
    );
  }
}
