import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/economy.dart';
import '../core/models/enums.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

class ShopPanel extends StatelessWidget {
  const ShopPanel({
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
          padding: const EdgeInsets.all(18),
          decoration: SystemTheme.systemBox(accent: SystemTheme.gold),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.diamond_outlined, color: SystemTheme.gold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLocale.t('shop_title'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${eco.manaCrystals}${AppLocale.t('crystals_short')} • ${eco.gateKeys}${AppLocale.t('keys_short')}',
                    style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF052E16).withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: SystemTheme.success.withValues(alpha: 0.6)),
                ),
                child: Text(
                  AppLocale.t('fair_guarantee'),
                  style: const TextStyle(color: Color(0xFFBBF7D0), fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    // Daily System Quest + Season Pass progress
                    Row(
                      children: [
                        Expanded(
                          child: _CardBox(
                            title: AppLocale.t('daily_gift'),
                            subtitle: eco.dailyClaimed
                                ? AppLocale.t('claimed_today')
                                : AppLocale.t('daily_reward_desc'),
                            buttonLabel: eco.dailyClaimed ? AppLocale.t('claimed') : AppLocale.t('claim_free'),
                            accent: SystemTheme.success,
                            onTap: eco.dailyClaimed
                                ? null
                                : () => controller.send(const GameCommand(type: CommandType.claimDailyBonus)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CardBox(
                            title: '${AppLocale.t('hunter_pass')} ${AppLocale.t('lv')}${eco.seasonLevel}',
                            subtitle: '${AppLocale.t('gates_cleared')}: ${eco.totalGatesCleared}  •  XP ${(eco.seasonProgress * 100).round()}%',
                            buttonLabel: AppLocale.t('buy_keys'),
                            accent: SystemTheme.border,
                            onTap: () => controller.send(const GameCommand(type: CommandType.buyKeyPack)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppLocale.t('pass_track_title'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 86,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: EconomyState.passRewards.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final lv = idx + 1;
                          final r = EconomyState.passRewards[lv]!;
                          final claimed = eco.claimedPassLevels.contains(lv);
                          final ready = !claimed && eco.seasonLevel >= lv;
                          final c = claimed
                              ? Colors.white24
                              : (ready ? SystemTheme.success : SystemTheme.border);
                          return Container(
                            width: 128,
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: c.withValues(alpha: 0.75)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${AppLocale.t('lv')}$lv • +${r.crystals}${AppLocale.t('crystals_short')} +${r.shards}${AppLocale.t('shards')} +${r.keys}${AppLocale.t('keys_short')}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: c, fontSize: 9.5, fontWeight: FontWeight.w800),
                                ),
                                SizedBox(
                                  width: double.infinity,
                                  height: 28,
                                  child: ElevatedButton(
                                    onPressed: ready
                                        ? () {
                                            sim.claimPassReward(lv);
                                            controller.frameTick.value++;
                                          }
                                        : null,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: claimed ? Colors.white12 : SystemTheme.success,
                                      foregroundColor: Colors.black,
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: Text(
                                      claimed ? AppLocale.t('claimed') : AppLocale.t('claim'),
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Pity Summon
                    _CardBox(
                      title: '${AppLocale.t('relic_altar')} (${eco.pityCounter}/${EconomyState.epicPityThreshold})',
                      subtitle: AppLocale.t('relic_desc'),
                      buttonLabel: AppLocale.t('summon'),
                      accent: SystemTheme.violet,
                      onTap: () => controller.send(const GameCommand(type: CommandType.summonRelic)),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      AppLocale.t('prestige_auras'),
                      style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final aura in AuraSkin.values) ...[
                          Builder(builder: (_) {
                            final owned = eco.unlockedAuras.contains(aura);
                            final equipped = eco.equippedAura == aura;
                            final c = Color(aura.colorHex);
                            return Container(
                              width: 162,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: equipped ? c : c.withValues(alpha: 0.45),
                                  width: equipped ? 2.2 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppLocale.t('aura_${aura.name}'),
                                    style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 12.5),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: equipped ? SystemTheme.success : c,
                                        foregroundColor: Colors.black,
                                        padding: const EdgeInsets.symmetric(vertical: 6),
                                      ),
                                      onPressed: () => controller.send(GameCommand(
                                        type: owned ? CommandType.equipAuraSkin : CommandType.buyAuraSkin,
                                        auraSkin: aura,
                                      )),
                                      child: Text(
                                        equipped
                                            ? AppLocale.t('equipped_btn')
                                            : (owned ? AppLocale.t('equip') : '${aura.crystalCost} ${AppLocale.t('crystals_short')}'),
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardBox extends StatelessWidget {
  const _CardBox({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: accent, fontWeight: FontWeight.w800, fontSize: 12.5)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            ),
            child: Text(buttonLabel, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11)),
          ),
        ],
      ),
    );
  }
}
