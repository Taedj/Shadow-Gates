import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/quest.dart';
import '../../engine/game_controller.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';

/// Compact quest pill bound to the first unclaimed objective in the Quest
/// Book catalog, the daily trial state, or the all-clear state.
class HudQuestPill extends StatelessWidget {
  const HudQuestPill({
    super.key,
    required this.controller,
    required this.layout,
    required this.onOpenQuests,
  });

  final GameController controller;
  final HudLayout layout;
  final VoidCallback onOpenQuests;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    final touchRect = layout.questPillTouchRect;
    final visualRect = layout.questPillRect;

    QuestDef? activeQuest;
    for (final quest in sim.availableQuests) {
      if (sim.claimedQuestIds.contains(quest.id)) continue;
      activeQuest ??= quest;
      if (quest.campId != null || quest.metric == QuestMetric.reportDungeon) {
        activeQuest = quest;
        break;
      }
    }

    final String title;
    final String progress;
    final bool claimable;
    String? description;
    if (activeQuest != null) {
      final current = sim.questProgress(activeQuest).clamp(0, activeQuest.target);
      title = sim.questTitle(activeQuest);
      progress = AppLocale.t('hud_quest_progress', {
        'c': '$current',
        't': '${activeQuest.target}',
      });
      claimable = current >= activeQuest.target;
      description = sim.questObjective(activeQuest);
    } else if (sim.dailyTrialReady) {
      title = AppLocale.t('hud_quest_daily');
      progress = '';
      claimable = true;
    } else {
      title = AppLocale.t('hud_quest_done');
      progress = '';
      claimable = false;
    }

    final accent = claimable ? SgTokens.emberGold : SgTokens.spectralCyan;
    final iconSize = math.max(12.0, visualRect.height * 0.50);
    final fontScale = metrics.unit;
    final badge = sim.hasClaimableQuest;

    final pill = Container(
      height: visualRect.height,
      padding: EdgeInsets.symmetric(
        horizontal: math.max(7.0, visualRect.height * 0.26),
      ),
      decoration: BoxDecoration(
        color: SgTokens.midnight,
        borderRadius: BorderRadius.circular(visualRect.height / 2),
        border: Border.all(
          color: accent.withValues(alpha: claimable ? 0.88 : 0.45),
          width: claimable ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.36),
            blurRadius: 7,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          SgHudAssets.resolve(
            context,
            HudLayoutSpec.assetQuestIcon,
            size: iconSize,
            accent: accent,
          ),
          SizedBox(width: math.max(4.0, metrics.gap * 0.8)),
          Expanded(
            child: Text(
              title,
              key: const Key('hud_quest_title'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: SgTokens.parchment,
                fontSize: math.max(8.6, 10.2 * fontScale),
                fontWeight: FontWeight.w800,
                height: 1.1,
              ),
            ),
          ),
          if (progress.isNotEmpty) ...[
            SizedBox(width: metrics.gap * 0.6),
            Text(
              progress,
              key: const Key('hud_quest_progress'),
              maxLines: 1,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: accent,
                fontSize: math.max(8.2, 9.6 * fontScale),
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
          ],
          if (claimable) ...[
            SizedBox(width: math.max(3.0, metrics.gap * 0.5)),
            Container(
              key: const Key('hud_quest_claim_dot'),
              width: math.max(6.0, visualRect.height * 0.16),
              height: math.max(6.0, visualRect.height * 0.16),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: SgTokens.emberGold,
              ),
            ),
          ],
          if (badge && !claimable) ...[
            SizedBox(width: math.max(3.0, metrics.gap * 0.5)),
            Container(
              key: const Key('hud_quest_badge'),
              width: math.max(6.0, visualRect.height * 0.16),
              height: math.max(6.0, visualRect.height * 0.16),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: SgTokens.bloodRed,
              ),
            ),
          ],
        ],
      ),
    );

    return SizedBox.fromSize(
      key: const Key('hud_quest_pill'),
      size: touchRect.size,
      child: Tooltip(
        message: description ?? title,
        waitDuration: const Duration(milliseconds: 500),
        child: Semantics(
          button: true,
          label: title,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenQuests,
            child: Center(child: pill),
          ),
        ),
      ),
    );
  }
}
