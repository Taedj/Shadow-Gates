import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/achievement.dart';
import '../core/models/codex.dart';
import '../core/models/commands.dart';
import '../core/models/quest.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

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
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 580),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: SystemTheme.systemBox(accent: SystemTheme.success),
          child: DefaultTabController(
            length: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_outlined, color: SystemTheme.success),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppLocale.t('quest_book'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Text(
                      '${eco.silver} ${AppLocale.t('silver')}',
                      style: const TextStyle(
                        color: Color(0xFFE2E8F0),
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                TabBar(
                  indicatorColor: SystemTheme.success,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white54,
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
                const SizedBox(height: 8),
                Expanded(
                  child: TabBarView(
                    children: [
                      _QuestsTab(controller: controller),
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
  const _QuestsTab({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final eco = sim.economy;

    return ListView(
      children: [
        Text(
          AppLocale.t('quest_desc'),
          style: const TextStyle(color: Colors.white60, fontSize: 11.5),
        ),
        const SizedBox(height: 8),
        // Daily System Trial & 7-Day Streak Card
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1B4B).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: sim.dailyTrialReady ? SystemTheme.gold : SystemTheme.violet,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.local_fire_department, color: SystemTheme.gold, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppLocale.t('daily_trial_title')}  •  ${AppLocale.t('daily_streak', {'d': '${sim.dailyStreak}'})}',
                      style: const TextStyle(
                        color: SystemTheme.gold,
                        fontWeight: FontWeight.w900,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      AppLocale.t('daily_trial_progress', {
                        'k': '${sim.dailyKills.clamp(0, 10)}',
                        'g': '${sim.dailyGathers.clamp(0, 3)}',
                        'c': '${sim.dailyGates.clamp(0, 1)}',
                      }),
                      style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: sim.dailyTrialReady
                    ? () => controller.send(const GameCommand(type: CommandType.claimDailyTrial))
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: sim.dailyTrialClaimed ? Colors.white12 : SystemTheme.gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                ),
                child: Text(
                  sim.dailyTrialClaimed ? AppLocale.t('completed') : AppLocale.t('claim'),
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // Silver -> Gold Exchange + Gathered Materials strip
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: eco.silver >= 100
                  ? () => controller.send(const GameCommand(type: CommandType.convertSilverToGold))
                  : null,
              icon: const Icon(Icons.currency_exchange, size: 15, color: SystemTheme.gold),
              label: Text(AppLocale.t('convert_silver'), style: const TextStyle(fontSize: 11)),
            ),
            for (final k in ResourceKind.values)
              if ((eco.materials[k] ?? 0) > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Text(
                    '${AppLocale.t('res_${k.name}')}: ${eco.materials[k]}',
                    style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600),
                  ),
                ),
          ],
        ),
        const SizedBox(height: 8),
        for (final q in QuestDef.catalog) ...[
          Builder(builder: (_) {
            final prog = sim.questProgress(q).clamp(0, q.target);
            final claimed = sim.claimedQuestIds.contains(q.id);
            final ready = !claimed && prog >= q.target;
            final accent = claimed
                ? Colors.white24
                : (ready ? SystemTheme.success : SystemTheme.border);

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.16),
                      border: Border.all(color: accent, width: 1.5),
                    ),
                    child: Text(
                      q.code,
                      style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 11),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocale.t('${q.id}_title'),
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          '${AppLocale.t('${q.id}_desc')} ($prog/${q.target})',
                          style: const TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '+${q.rewardSilver}${AppLocale.t('silver_short')} • +${q.rewardGold}${AppLocale.t('gold_short')} • +${q.rewardCrystals}${AppLocale.t('crystals_short')} • +${q.rewardKeys}${AppLocale.t('keys_short')}',
                          style: const TextStyle(color: SystemTheme.gold, fontSize: 10.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: ready
                        ? () => controller.send(GameCommand(
                              type: CommandType.claimQuestReward,
                              questId: q.id,
                            ))
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: claimed ? Colors.white12 : SystemTheme.success,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    ),
                    child: Text(
                      claimed ? AppLocale.t('completed') : AppLocale.t('claim'),
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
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
    return ListView.separated(
      itemCount: AchievementDef.catalog.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final a = AchievementDef.catalog[i];
        final prog = sim.achievementProgress(a).clamp(0, a.target);
        final claimed = sim.claimedAchievementIds.contains(a.id);
        final ready = !claimed && prog >= a.target;
        final accent = claimed
            ? Colors.white24
            : (ready ? SystemTheme.gold : SystemTheme.violet);

        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: accent.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Icon(Icons.emoji_events_outlined, color: accent, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocale.t('${a.id}_title'),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      '${AppLocale.t('${a.id}_desc')} ($prog/${a.target})',
                      style: const TextStyle(color: Colors.white60, fontSize: 11),
                    ),
                    Text(
                      '+${a.rewardCrystals}${AppLocale.t('crystals_short')} • +${a.rewardShards} ${AppLocale.t('shards')}',
                      style: const TextStyle(color: SystemTheme.gold, fontSize: 10.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              ElevatedButton(
                onPressed: ready
                    ? () => controller.send(GameCommand(
                          type: CommandType.claimAchievement,
                          achievementId: a.id,
                        ))
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: claimed ? Colors.white12 : SystemTheme.gold,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: Text(
                  claimed ? AppLocale.t('completed') : AppLocale.t('claim'),
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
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
    return ListView.separated(
      itemCount: CodexEntry.catalog.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final entry = CodexEntry.catalog[i];
        final c = Color(entry.colorHex);
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: c.withValues(alpha: 0.65)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.auto_stories, color: c, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppLocale.t(entry.titleKey),
                            style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                        Text(
                          AppLocale.t(entry.categoryKey),
                          style: const TextStyle(color: Colors.white38, fontSize: 9.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      AppLocale.t(entry.loreKey),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, height: 1.3),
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
