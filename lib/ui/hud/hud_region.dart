import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/enums.dart';
import '../../engine/game_controller.dart';
import '../design_system.dart';
import 'hud_layout.dart';

/// Top-center region pill. In the hub it shows the active overworld region
/// name; in a dungeon it shows the encounter summary (rank/tower, wave, foes).
class HudRegionPill extends StatelessWidget {
  const HudRegionPill({
    super.key,
    required this.controller,
    required this.layout,
    this.regionLabel,
  });

  final GameController controller;
  final HudLayout layout;
  final String? regionLabel;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    final rect = layout.regionPillRect;

    final String label;
    if (sim.inMappedGate) {
      label = sim.routeObjective!;
    } else if (sim.playArea == PlayArea.overworld) {
      label = sim.campStatus ?? regionLabel ?? '';
    } else if (sim.inTowerMode) {
      label =
          '${AppLocale.t('tower_floor', {'f': '${sim.displayedTowerFloor}'})} • ${AppLocale.t('foes')} ${sim.enemies.length}';
    } else {
      label =
          '${sim.currentRank.label} • ${AppLocale.t('wave_short')} ${sim.currentWave}/${sim.layout.totalWaves} • ${AppLocale.t('foes')} ${sim.enemies.length}';
    }
    if (label.isEmpty) return SizedBox.shrink(key: const Key('hud_region_pill'));

    final accent = sim.playArea == PlayArea.overworld
        ? SgTokens.spectralCyan
        : Color(sim.currentRank.colorHex);
    final fontSize = math.max(8.6, metrics.sp(10.5));

    return SizedBox.fromSize(
      key: const Key('hud_region_pill'),
      size: rect.size,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: math.max(6.0, rect.height * 0.34)),
        decoration: BoxDecoration(
          color: SgTokens.midnight,
          borderRadius: BorderRadius.circular(rect.height / 2),
          border: Border.all(
            color: accent.withValues(alpha: 0.46),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.34),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: math.max(3.0, rect.height * 0.11),
              height: math.max(3.0, rect.height * 0.11),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent,
              ),
            ),
            SizedBox(width: math.max(4.0, rect.height * 0.24)),
            Flexible(
              child: Text(
                label,
                key: const Key('hud_region_label'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: SgTokens.parchment,
                  fontSize: fontSize,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
