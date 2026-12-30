import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/codex.dart';
import '../core/models/engine_config.dart';
import '../core/models/commands.dart';
import '../engine/game_controller.dart';
import 'design_system.dart';
import 'system_theme.dart';

/// Compact 2-column tabbed MMO Quest Book panel.
class QuestPanel extends StatelessWidget {
  const QuestPanel({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final eco = sim.economy;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 372),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: SystemTheme.systemBox(accent: SgTokens.success),
          child: DefaultTabController(
            length: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_outlined, color: SgTokens.success, size: 17),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        AppLocale.t('quest_book'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${eco.silver} ${AppLocale.t('silver')}',
                      style: const TextStyle(
                        color: Color(0xFFE2E8F0),
                        fontWeight: FontWeight.w800,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                      padding: EdgeInsets.zero,
                      onPressed: onClose,
                      icon: const Icon(Icons.close, color: Colors.white70, size: 19),
                    ),
                  ],
                ),
                SizedBox(
                  height: 30,
                  child: TabBar(
                    indicatorColor: SgTokens.success,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white54,
                    labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    tabs: [
                      Tab(text: AppLocale.t('tab_quests')),
                      Tab(
                        text: sim.hasClaimableAchievement
                            ? '${AppLocale.t('tab_achievements')} •'
                            : AppLocale.t('tab_achievements'),
                      ),
                      Tab(text: AppLocale.t('tab_codex')),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: TabBarView(
                    children: [
                      _QuestsTab(controller: controller, onClose: onClose),
                      _AchievementsTab(controller: controller),
                      const _CodexTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuestsTab extends StatelessWidget {
  const _QuestsTab({required this.controller, required this.onClose});
  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final eco = sim.economy;
    final quests = sim.availableQuests;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top strip: Daily Trial + Silver Exchange
        Row(
          children: [
            Expanded(
              flex: 7,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1B4B).withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: sim.dailyTrialReady ? SgTokens.emberGold : SgTokens.arcaneViolet,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.local_fire_department, color: SgTokens.emberGold, size: 18),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AppLocale.t('daily_trial_title')} • ${AppLocale.t('daily_streak', {'d': '${sim.dailyStreak}'})}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: SgTokens.emberGold,
                              fontWeight: FontWeight.w900,
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            AppLocale.t('daily_trial_progress', {
                              'k': '${sim.dailyKills.clamp(0, 10)}',
                              'g': '${sim.dailyGathers.clamp(0, 3)}',
                              'c': '${sim.dailyGates.clamp(0, 1)}',
                            }),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 9),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 24,
                      child: ElevatedButton(
                        onPressed: sim.dailyTrialReady
                            ? () => controller.send(const GameCommand(type: CommandType.claimDailyTrial))
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: sim.dailyTrialClaimed ? Colors.white12 : SgTokens.emberGold,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: Text(
                          sim.dailyTrialClaimed ? AppLocale.t('completed') : AppLocale.t('claim'),
                          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              flex: 4,
              child: SizedBox(
                height: 44,
                child: OutlinedButton.icon(
                  onPressed: eco.silver >= 100
                      ? () => controller.send(const GameCommand(type: CommandType.convertSilverToGold))
                      : null,
                  icon: const Icon(Icons.currency_exchange, size: 15, color: SgTokens.emberGold),
                  label: Text(
                    AppLocale.t('convert_silver'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        // 2-column Quest grid
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              mainAxisExtent: 76,
            ),
            itemCount: quests.length,
            itemBuilder: (_, idx) {
              final q = quests[idx];
              final prog = sim.questProgress(q).clamp(0, q.target);
              final claimed = sim.claimedQuestIds.contains(q.id);
              final ready = !claimed && prog >= q.target;
              final accent = claimed
                  ? Colors.white24
                  : (ready ? SgTokens.success : SgTokens.spectralCyan);

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1020),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: accent.withValues(alpha: 0.7)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: accent.withValues(alpha: 0.16),
                        border: Border.all(color: accent, width: 1.3),
                      ),
                      child: Text(
                        q.code,
                        style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 9),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            sim.questTitle(q),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10),
                          ),
                          Text(
                            sim.questObjective(q),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 10),
                          ),
                          Text(
                            '$prog/${q.target} • ${sim.questRewards(q)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: SgTokens.emberGold, fontSize: 8.5, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: q.target <= 0 ? 0 : (prog / q.target).clamp(0.0, 1.0),
                              minHeight: 3,
                              backgroundColor: Colors.white12,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: ready
                            ? () {
                                controller.send(GameCommand(
                                  type: CommandType.claimQuestReward,
                                  questId: q.id,
                                ));
                                if (sim.activeStoryTitle != null) onClose();
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: claimed ? Colors.white12 : SgTokens.success,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                        ),
                        child: Text(
                          AppLocale.t(claimed ? 'completed' : q.choiceGroup == null ? 'claim' : 'quest_choice'),
                          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _AchievementsTab extends StatelessWidget {
  const _AchievementsTab({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final achievements = sim.achievements;
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: 76,
      ),
      itemCount: achievements.length,
      itemBuilder: (_, i) {
        final a = achievements[i];
        final prog = sim.achievementProgress(a).clamp(0, a.target);
        final claimed = sim.claimedAchievementIds.contains(a.id);
        final ready = !claimed && prog >= a.target;
        final accent = claimed
            ? Colors.white24
            : (ready ? SgTokens.emberGold : SgTokens.arcaneViolet);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1020),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: accent.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: accent, size: 22),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (AppLocale.isAr ? a.titleAr : a.titleEn) ?? AppLocale.t('${a.id}_title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 10),
                    ),
                    Text(
                      (AppLocale.isAr ? a.bodyAr : a.bodyEn) ?? AppLocale.t('${a.id}_desc'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 10),
                    ),
                    Text(
                      '$prog/${a.target} • +${a.rewardCrystals}${AppLocale.t('crystals_short')} +${a.rewardShards} ${AppLocale.t('shards')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: SgTokens.emberGold, fontSize: 8.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: a.target <= 0 ? 0 : (prog / a.target).clamp(0.0, 1.0),
                        minHeight: 3,
                        backgroundColor: Colors.white12,
                        color: accent,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: ready
                      ? () => controller.send(GameCommand(
                            type: CommandType.claimAchievement,
                            achievementId: a.id,
                          ))
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: claimed ? Colors.white12 : SgTokens.emberGold,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                  ),
                  child: Text(
                    claimed ? AppLocale.t('completed') : AppLocale.t('claim'),
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CodexTab extends StatelessWidget {
  const _CodexTab();

  @override
  Widget build(BuildContext context) {
    final authored = EngineConfig.active?.codex ?? const <EngineSystemMessage>[];
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 3.1,
      ),
      itemCount: CodexEntry.catalog.length + authored.length,
      itemBuilder: (_, i) {
        final message = i < authored.length ? authored[i] : null;
        final entry = message == null ? CodexEntry.catalog[i - authored.length] : null;
        final c = Color(entry?.colorHex ?? 0xFF38BDF8);
        return Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: const Color(0xFF0A1020),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: c.withValues(alpha: 0.65)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.auto_stories, color: c, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message == null ? AppLocale.t(entry!.titleKey)
                          : AppLocale.isAr ? message.titleAr : message.titleEn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 10),
                    ),
                    const SizedBox(height: 2),
                    Expanded(
                      child: Text(
                        message == null ? AppLocale.t(entry!.loreKey)
                            : AppLocale.isAr ? message.bodyAr : message.bodyEn,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70, fontSize: 8.8, height: 1.2),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
