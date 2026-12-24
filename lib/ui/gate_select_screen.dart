import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../core/models/economy.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

class GateSelectPanel extends StatelessWidget {
  const GateSelectPanel({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 560),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(18),
          decoration: SystemTheme.systemBox(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.blur_circular, color: SystemTheme.border),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLocale.t('gate_selection'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: const Color(0xFF172554),
                    label: Text(
                      '${AppLocale.t('keys')}: ${sim.economy.gateKeys}',
                      style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold, fontSize: 11),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                AppLocale.t('gate_desc'),
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 10),
              // Featured Endless Abyss Tower Card
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF3B0764).withValues(alpha: 0.72),
                      const Color(0xFF0F172A),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: SystemTheme.violet, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.account_balance, color: SystemTheme.gold, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${AppLocale.t('tower_title')}  •  ${AppLocale.t('tower_best', {'f': '${sim.bestTowerFloor}'})}',
                            style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.w900, fontSize: 12.5),
                          ),
                          Text(
                            AppLocale.t('tower_desc'),
                            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () {
                        controller.send(const GameCommand(type: CommandType.enterTowerFloor));
                        onClose();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SystemTheme.violet,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      child: Text(
                        AppLocale.t('tower_enter', {'f': '${sim.currentTowerFloor}'}),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: GateRank.values.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final rank = GateRank.values[index];
                    final accent = Color(rank.colorHex);
                    final odds = EconomyState.dungeonDropOdds(rank);
                    final epicPct = ((odds[ItemRarity.epic] ?? 0) * 100).toStringAsFixed(1);
                    final legPct = ((odds[ItemRarity.legendary] ?? 0) * 100).toStringAsFixed(1);
                    final mythPct = ((odds[ItemRarity.mythic] ?? 0) * 100).toStringAsFixed(2);
                    final canAfford = sim.economy.gateKeys >= rank.keyCost;

                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: accent.withValues(alpha: 0.65)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.18),
                              border: Border.all(color: accent, width: 2),
                            ),
                            child: Text(
                              rank.label,
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w900,
                                fontSize: rank == GateRank.red ? 12 : 18,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocale.t('rank_${rank.name}'),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  rank == GateRank.red
                                      ? AppLocale.t('affix_${sim.currentWeeklyAffix.name}')
                                      : '${AppLocale.t('rec_lv')} ${rank.recommendedLevel}  •  ${AppLocale.t('rarity_epic')} $epicPct%  •  ${AppLocale.t('rarity_legendary')} $legPct%  •  ${AppLocale.t('rarity_mythic')} $mythPct%',
                                  style: TextStyle(
                                    color: rank == GateRank.red ? const Color(0xFFFCA5A5) : Colors.white60,
                                    fontSize: 11,
                                    fontWeight: rank == GateRank.red ? FontWeight.w700 : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: canAfford
                                ? () {
                                    controller.send(GameCommand(
                                      type: CommandType.enterGate,
                                      gateRank: rank,
                                    ));
                                    onClose();
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: accent,
                              foregroundColor: Colors.black,
                            ),
                            child: Text(
                              rank.keyCost == 0 ? AppLocale.t('enter_free') : AppLocale.t('enter_key'),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
