import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/economy.dart';
import '../core/models/enums.dart';
import '../engine/game_controller.dart';
import 'design_system.dart';
import 'system_theme.dart';

/// No-scroll 2-column landscape MMO Shop, Relic Altar, Hunter Pass & Auras panel.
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
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 372),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: SystemTheme.systemBox(accent: SgTokens.emberGold),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.diamond_outlined, color: SgTokens.emberGold, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      AppLocale.t('shop_title'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Text(
                    '${eco.manaCrystals}${AppLocale.t('crystals_short')} • ${eco.gateKeys}${AppLocale.t('keys_short')}',
                    style: const TextStyle(
                      color: SgTokens.emberGold,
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
              const SizedBox(height: 6),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left column: Daily Gift + Key Pack + Relic Altar
                    Expanded(
                      flex: 5,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _CompactShopCard(
                            title: AppLocale.t('daily_gift'),
                            subtitle: eco.dailyClaimed
                                ? AppLocale.t('claimed_today')
                                : AppLocale.t('daily_reward_desc'),
                            buttonLabel: eco.dailyClaimed
                                ? AppLocale.t('claimed')
                                : AppLocale.t('claim_free'),
                            accent: SgTokens.success,
                            onTap: eco.dailyClaimed
                                ? null
                                : () => controller.send(const GameCommand(type: CommandType.claimDailyBonus)),
                          ),
                          _CompactShopCard(
                            title: '${AppLocale.t('hunter_pass')} ${AppLocale.t('lv')}${eco.seasonLevel}',
                            subtitle: '${AppLocale.t('gates_cleared')}: ${eco.totalGatesCleared} • XP ${(eco.seasonProgress * 100).round()}%',
                            buttonLabel: AppLocale.t('buy_keys', {'cost': '${sim.keyPackCost}'}),
                            accent: SgTokens.spectralCyan,
                            onTap: () => controller.send(const GameCommand(type: CommandType.buyKeyPack)),
                          ),
                          _CompactShopCard(
                            title: '${AppLocale.t('relic_altar')} (${eco.pityCounter}/${EconomyState.epicPityThreshold})',
                            subtitle: AppLocale.t('relic_desc'),
                            buttonLabel: AppLocale.t('summon'),
                            accent: SgTokens.arcaneViolet,
                            progress: (eco.pityCounter / EconomyState.epicPityThreshold).clamp(0.0, 1.0),
                            onTap: () => controller.send(const GameCommand(type: CommandType.summonRelic)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Right column: Hunter Pass Track + 2×2 Prestige Auras
                    Expanded(
                      flex: 6,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1020),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              AppLocale.t('pass_track_title'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                for (var idx = 0; idx < EconomyState.passRewards.length; idx++) ...[
                                  Builder(builder: (_) {
                                    final lv = idx + 1;
                                    final r = EconomyState.passRewards[lv]!;
                                    final claimed = eco.claimedPassLevels.contains(lv);
                                    final ready = !claimed && eco.seasonLevel >= lv;
                                    final c = claimed
                                        ? Colors.white24
                                        : (ready ? SgTokens.success : SgTokens.spectralCyan);
                                    return Expanded(
                                      child: Container(
                                        margin: const EdgeInsets.symmetric(horizontal: 2),
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF0F172A),
                                          borderRadius: BorderRadius.circular(7),
                                          border: Border.all(color: c.withValues(alpha: 0.7)),
                                        ),
                                        child: Column(
                                          children: [
                                            Text(
                                              '${AppLocale.t('lv')}$lv',
                                              style: TextStyle(color: c, fontSize: 9, fontWeight: FontWeight.w900),
                                            ),
                                            Text(
                                              '+${r.crystals}${AppLocale.t('crystals_short')}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white60, fontSize: 7.5),
                                            ),
                                            const SizedBox(height: 3),
                                            SizedBox(
                                              width: double.infinity,
                                              height: 20,
                                              child: ElevatedButton(
                                                onPressed: ready
                                                    ? () {
                                                        sim.claimPassReward(lv);
                                                        controller.frameTick.value++;
                                                      }
                                                    : null,
                                                style: ElevatedButton.styleFrom(
                                                  backgroundColor: claimed ? Colors.white12 : SgTokens.success,
                                                  foregroundColor: Colors.black,
                                                  padding: EdgeInsets.zero,
                                                ),
                                                child: Text(
                                                  claimed ? '✓' : AppLocale.t('claim'),
                                                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w900),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                                ],
                              ],
                            ),
                            const Divider(color: Colors.white12, height: 14),
                            Text(
                              AppLocale.t('prestige_auras'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Expanded(
                              child: GridView.count(
                                crossAxisCount: 2,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                                childAspectRatio: 2.35,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  for (final aura in AuraSkin.values)
                                    _AuraCard(controller: controller, aura: aura),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _CompactShopCard extends StatelessWidget {
  const _CompactShopCard({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.accent,
    required this.onTap,
    this.progress,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
  final Color accent;
  final VoidCallback? onTap;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1020),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.65)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 9.2, height: 1.15),
                ),
                if (progress != null) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 3.5,
                      backgroundColor: Colors.white12,
                      color: accent,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 30,
            child: ElevatedButton(
              onPressed: onTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: Text(
                buttonLabel,
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 10),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuraCard extends StatelessWidget {
  const _AuraCard({required this.controller, required this.aura});
  final GameController controller;
  final AuraSkin aura;

  @override
  Widget build(BuildContext context) {
    final eco = controller.sim.economy;
    final owned = eco.unlockedAuras.contains(aura);
    final equipped = eco.equippedAura == aura;
    final c = Color(aura.colorHex);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: equipped ? c : c.withValues(alpha: 0.45),
          width: equipped ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [c, c.withValues(alpha: 0.2), Colors.transparent],
                  ),
                  border: Border.all(color: c, width: 1.2),
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  AppLocale.t('aura_${aura.name}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 10),
                ),
              ),
            ],
          ),
          SizedBox(
            height: 22,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: equipped ? SgTokens.success : c,
                foregroundColor: Colors.black,
                padding: EdgeInsets.zero,
              ),
              onPressed: () => controller.send(GameCommand(
                type: owned ? CommandType.equipAuraSkin : CommandType.buyAuraSkin,
                auraSkin: aura,
              )),
              child: Text(
                equipped
                    ? AppLocale.t('equipped_btn')
                    : (owned ? AppLocale.t('equip') : '${aura.crystalCost} ${AppLocale.t('crystals_short')}'),
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
