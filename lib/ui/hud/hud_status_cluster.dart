import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/enums.dart';
import '../../engine/game_controller.dart';
import '../../engine/world_art_assets.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';
import 'hud_widgets.dart';

/// Circular class portrait with a restrained ring frame. The portrait asset is
/// resolved through [SgHudAssets] so future art can replace the placeholder.
class HudPortrait extends StatelessWidget {
  const HudPortrait({
    super.key,
    required this.controller,
    required this.layout,
  });

  final GameController controller;
  final HudLayout layout;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final rect = layout.portraitRect;
    final accent = SgHudAssets.descriptor(
          HudLayoutSpec.portraitAssetFor(sim.hunterClass.name),
        )?.defaultAccent ??
        SgTokens.spectralCyan;
    final portraitKey = HudLayoutSpec.portraitAssetFor(sim.hunterClass.name);
    final remotePortrait = WorldArtAssets.resolve(portraitKey) ??
        WorldArtAssets.resolve('portrait.${sim.hunterClass.name}') ??
        WorldArtAssets.resolve('portrait.monarch');
    final portrait = remotePortrait != null
        ? RawImage(image: remotePortrait, fit: BoxFit.cover)
        : SgHudAssets.resolve(
            context,
            portraitKey,
            size: rect.width,
            accent: accent,
          );
    return SizedBox.fromSize(
      key: const Key('hud_portrait'),
      size: rect.size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: SgTokens.midnight,
              border: Border.all(
                color: accent.withValues(alpha: 0.9),
                width: math.max(1.6, rect.width * 0.04),
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: 0.24),
                  blurRadius: 7,
                ),
              ],
            ),
            child: ClipOval(child: portrait),
          ),
          if (SgHudAssets.hasOverride(HudLayoutSpec.assetPortraitFrame))
            SgHudAssets.resolve(
              context,
              HudLayoutSpec.assetPortraitFrame,
              size: rect.width,
              accent: accent,
            ),
        ],
      ),
    );
  }
}

/// Compact status panel showing level, rank, CP, red HP bar and cyan MP bar.
class HudStatusPanel extends StatelessWidget {
  const HudStatusPanel({
    super.key,
    required this.controller,
    required this.layout,
  });

  final GameController controller;
  final HudLayout layout;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    final hpRatio = sim.derived.maxHp <= 0
        ? 0.0
        : sim.playerHp / sim.derived.maxHp;
    final mpRatio = sim.derived.maxMp <= 0
        ? 0.0
        : sim.playerMp / sim.derived.maxMp;
    final rect = layout.statusPanelRect;
    final leadingPad = math.max(8.0, metrics.gap * 1.4);
    final gap = math.max(1.2, metrics.gap * 0.34);
    final hpHeight = (metrics.statusPanelHeight * 0.14).clamp(3.0, 6.0);
    final mpHeight = (metrics.statusPanelHeight * 0.10).clamp(2.2, 4.5);

    return SizedBox.fromSize(
      key: const Key('hud_status_panel'),
      size: rect.size,
      child: Container(
        padding: EdgeInsets.only(
          left: leadingPad,
          right: metrics.gap * 0.7,
          top: gap,
          bottom: gap,
        ),
        decoration: BoxDecoration(
          color: SgTokens.midnight,
          borderRadius: BorderRadius.circular(
            (metrics.statusPanelHeight * 0.30).clamp(8.0, 18.0),
          ),
          border: Border.all(
            color: SgTokens.spectralCyan.withValues(alpha: 0.34),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${AppLocale.t('lv')}${sim.level}  ${sim.currentRank.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: SgTokens.parchment,
                      fontSize: metrics.sp(10.5),
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
                SizedBox(width: metrics.gap * 0.5),
                Text(
                  '${AppLocale.t('cp')} ${sim.powerScore}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: SgTokens.emberGold,
                    fontSize: metrics.sp(9.8),
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ],
            ),
            SizedBox(height: gap),
            HudStatBar(
              key: const Key('hud_hp_bar'),
              ratio: hpRatio,
              fillColor: SgTokens.healthRed,
              backColor: SgTokens.hpBack,
              height: hpHeight,
            ),
            SizedBox(height: math.max(1.2, gap * 0.7)),
            HudStatBar(
              key: const Key('hud_mp_bar'),
              ratio: mpRatio,
              fillColor: SgTokens.manaCyan,
              backColor: SgTokens.mpBack,
              height: mpHeight,
            ),
            SizedBox(height: math.max(1.0, gap * 0.55)),
            HudStatBar(
              key: const Key('hud_xp_bar'),
              ratio: sim.xpRatio,
              fillColor: SgTokens.emberGold.withValues(alpha: 0.8),
              backColor: Colors.white.withValues(alpha: 0.08),
              height: math.max(1.3, metrics.unit * 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three circular shortcuts in a horizontal row under the top-left cluster.
class HudShortcuts extends StatelessWidget {
  const HudShortcuts({
    super.key,
    required this.controller,
    required this.layout,
    required this.onToggleLanguage,
    required this.onToggleDebug,
    required this.onTogglePause,
  });

  final GameController controller;
  final HudLayout layout;
  final VoidCallback onToggleLanguage;
  final VoidCallback onToggleDebug;
  final VoidCallback onTogglePause;

  static Rect boundsOf(HudLayout layout) {
    final first = layout.shortcutRects.first;
    final hit = layout.metrics.shortcutHitSize;
    final gap = layout.metrics.gap;
    return Rect.fromLTWH(
      first.left,
      first.top,
      hit * 3 + gap * 2,
      hit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final metrics = layout.metrics;
    final sim = controller.sim;
    final hit = metrics.shortcutHitSize;
    final visual = metrics.shortcutDiameter;
    final gap = metrics.gap;
    final inDungeon = sim.phase == GamePhase.inDungeon && !sim.paused;
    final langText = AppLocale.isAr ? 'EN' : 'ع';

    return SizedBox(
      width: hit * 3 + gap * 2,
      height: hit,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            width: hit,
            height: hit,
            child: HudCircleButton(
              key: const Key('hud_shortcut_language'),
              actionId: 'language',
              label: AppLocale.t('tt_lang'),
              tooltip: AppLocale.t('tt_lang'),
              hitSize: hit,
              visualSize: visual,
              fontScale: metrics.unit,
              accent: SgTokens.spectralCyan,
              onTap: onToggleLanguage,
              child: Center(
                child: Text(
                  langText,
                  maxLines: 1,
                  style: TextStyle(
                    color: SgTokens.spectralCyan,
                    fontSize: math.max(9.0, visual * 0.34),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: hit + gap,
            top: 0,
            width: hit,
            height: hit,
            child: HudCircleButton(
              key: const Key('hud_shortcut_debug'),
              actionId: 'debug',
              label: AppLocale.t('tt_debug'),
              tooltip: AppLocale.t('tt_debug'),
              iconAssetId: HudLayoutSpec.assetShortcutDebug,
              hitSize: hit,
              visualSize: visual,
              fontScale: metrics.unit,
              accent: SgTokens.emberGold,
              showLabel: false,
              onTap: onToggleDebug,
            ),
          ),
          Positioned(
            left: (hit + gap) * 2,
            top: 0,
            width: hit,
            height: hit,
            child: HudCircleButton(
              key: const Key('hud_shortcut_pause'),
              actionId: 'pause',
              label: AppLocale.t('tt_pause'),
              tooltip: AppLocale.t('tt_pause'),
              iconAssetId: HudLayoutSpec.assetShortcutPause,
              hitSize: hit,
              visualSize: visual,
              fontScale: metrics.unit,
              accent: SgTokens.parchment,
              showLabel: false,
              enabled: inDungeon,
              onTap: inDungeon ? onTogglePause : null,
            ),
          ),
        ],
      ),
    );
  }
}
