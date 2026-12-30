import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../core/models/game_catalog.dart';
import '../core/models/item.dart';
import '../core/models/quest.dart';
import '../core/systems/simulation.dart';
import '../engine/game_controller.dart';
import 'hud/hud_assets.dart';
import 'design_system.dart';
import 'system_theme.dart';

/// No-scroll 2-column landscape MMO Forge & Craft panel.
class ForgePanel extends StatelessWidget {
  const ForgePanel({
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
          decoration: SystemTheme.systemBox(accent: Colors.orangeAccent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.hardware, color: Colors.orangeAccent, size: 17),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      AppLocale.t('forge_title'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (SgHudAssets.hasOverride('icon.currency.shard'))
                    SgHudAssets.resolve(context, 'icon.currency.shard',
                        size: 14, accent: SgTokens.arcaneViolet),
                  Text(
                    '${eco.gold}${AppLocale.t('gold_short')} • ${eco.shadowShards} ${AppLocale.t('shards')} • ${eco.silver}${AppLocale.t('silver_short')}',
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
              const SizedBox(height: 4),
              // Compact material bar
              Wrap(
                spacing: 4,
                runSpacing: 3,
                children: [
                  for (final k in ResourceKind.values)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A1020),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: (eco.materials[k] ?? 0) > 0
                              ? Colors.orangeAccent.withValues(alpha: 0.6)
                              : Colors.white12,
                        ),
                      ),
                      child: Text(
                        '${AppLocale.t('res_${k.name}')}: ${eco.materials[k] ?? 0}',
                        style: TextStyle(
                          color: (eco.materials[k] ?? 0) > 0 ? Colors.white : Colors.white38,
                          fontSize: 8.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left column: Craft cards + Salvage + Refine + Potions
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              AppLocale.t('guaranteed_craft'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                for (final rarity in [
                                  ItemRarity.epic,
                                  ItemRarity.legendary,
                                  ItemRarity.mythic,
                                ])
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 3),
                                      child: _CraftCard(
                                        rarity: rarity,
                                        shards: GameSimulation.craftShardCost(rarity),
                                        gold: GameSimulation.craftGoldCost(rarity),
                                        canAfford: eco.shadowShards >=
                                                GameSimulation.craftShardCost(rarity) &&
                                            eco.gold >=
                                                GameSimulation.craftGoldCost(rarity),
                                        onCraft: (designId) => controller.send(GameCommand(
                                          designId: designId,
                                          type: CommandType.craftGuaranteedGear,
                                          targetRarity: rarity,
                                        )),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              AppLocale.t('bulk_salvage'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Row(
                              children: [
                                for (final r in [
                                  ItemRarity.common,
                                  ItemRarity.uncommon,
                                  ItemRarity.rare,
                                ])
                                  Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 2),
                                      child: SizedBox(
                                        height: 28,
                                        child: OutlinedButton(
                                          onPressed: () => controller.send(GameCommand(
                                            type: CommandType.salvageByRarity,
                                            targetRarity: r,
                                          )),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Color(r.colorHex),
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            side: BorderSide(
                                              color: Color(r.colorHex).withValues(alpha: 0.65),
                                            ),
                                          ),
                                          child: Text(
                                            '${AppLocale.t('salvage_le')} ${AppLocale.t('rarity_${r.name}')}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 28,
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        sim.refineScrapToSilver();
                                        controller.frameTick.value++;
                                      },
                                      icon: const Icon(Icons.monetization_on_outlined,
                                          size: 13, color: Color(0xFFCBD5E1)),
                                      label: Text(
                                        AppLocale.t('refine_scrap'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 4),
                                        foregroundColor: const Color(0xFFE2E8F0),
                                        side: const BorderSide(color: Color(0xFF94A3B8)),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: SizedBox(
                                    height: 28,
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        sim.refineRareMatToShards();
                                        controller.frameTick.value++;
                                      },
                                      icon: const Icon(Icons.auto_awesome,
                                          size: 13, color: SgTokens.arcaneViolet),
                                      label: Text(
                                        AppLocale.t('refine_essence'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 4),
                                        foregroundColor: const Color(0xFFE9D5FF),
                                        side: const BorderSide(color: SgTokens.arcaneViolet),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 30,
                                    child: OutlinedButton.icon(
                                      onPressed: () => controller.send(const GameCommand(
                                        type: CommandType.craftPotion,
                                        isHpPotion: true,
                                      )),
                                      icon: const Icon(Icons.local_hospital,
                                          size: 14, color: SgTokens.success),
                                      label: Text(
                                        '${AppLocale.t('hp_potion')} (${eco.hpPotions})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        foregroundColor: SgTokens.success,
                                        side: const BorderSide(color: SgTokens.success),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: SizedBox(
                                    height: 30,
                                    child: OutlinedButton.icon(
                                      onPressed: () => controller.send(const GameCommand(
                                        type: CommandType.craftPotion,
                                        isHpPotion: false,
                                      )),
                                      icon: const Icon(Icons.water_drop,
                                          size: 14, color: SgTokens.spectralCyan),
                                      label: Text(
                                        '${AppLocale.t('mp_potion')} (${eco.mpPotions})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 6),
                                        foregroundColor: SgTokens.spectralCyan,
                                        side: const BorderSide(color: SgTokens.spectralCyan),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Right column: All 6 enhance slots visible in 2×3 grid
                    Expanded(
                      flex: 5,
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
                              AppLocale.t('enhance_slots'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Expanded(
                              child: GridView.count(
                                crossAxisCount: 2,
                                mainAxisSpacing: 6,
                                crossAxisSpacing: 6,
                                childAspectRatio: 1.85,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  for (final slot in EquipmentSlot.values)
                                    _EnhanceSlotCard(
                                      controller: controller,
                                      slot: slot,
                                    ),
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

class _CraftCard extends StatelessWidget {
  const _CraftCard({
    required this.rarity,
    required this.shards,
    required this.gold,
    required this.canAfford,
    required this.onCraft,
  });

  final ItemRarity rarity;
  final int shards;
  final int gold;
  final bool canAfford;
  final ValueChanged<String?> onCraft;

  Future<void> _chooseDesign(BuildContext context, List<MapEntry<String, GearDesign>> designs) async {
    if (designs.isEmpty) {
      onCraft(null);
      return;
    }
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(AppLocale.t('craft')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(AppLocale.t('rarity_${rarity.name}')),
          ),
          for (final entry in designs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, entry.key),
              child: Text([
                entry.value.name.localized(AppLocale.isAr),
                AppLocale.t('slot_${entry.value.slot.name}'),
                if (GameCatalog.active?.sets[entry.value.setId] case final set?)
                  '${set.name.localized(AppLocale.isAr)} ×${set.pieces} · '
                  '${AppLocale.isAr ? 'دفاع' : 'DEF'} +${set.defensePct}%',
              ].join(' · ')),
            ),
        ],
      ),
    );
    if (context.mounted && choice != null) onCraft(choice.isEmpty ? null : choice);
  }

  @override
  Widget build(BuildContext context) {
    final c = Color(rarity.colorHex);
    final designs = (GameCatalog.active?.gear ?? const <String, GearDesign>{})
        .entries.where((entry) => entry.value.rarity == rarity).toList();
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: c.withValues(alpha: 0.72)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            [
              AppLocale.t('rarity_${rarity.name}'),
              if (GameCatalog.active?.forge[rarity]?.slot case final slot?)
                AppLocale.t('slot_${slot.name}'),
              if (GameCatalog.active?.forge[rarity]?.qualityPct case final quality?)
                '$quality%',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 10.5),
          ),
          const SizedBox(height: 2),
          Text(
            '$shards ${AppLocale.t('shards')} • $gold${AppLocale.t('gold_short')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white60, fontSize: 8.5),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: double.infinity,
            height: 24,
            child: ElevatedButton(
              onPressed: canAfford ? () => _chooseDesign(context, designs) : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: c,
                foregroundColor: Colors.black,
                padding: EdgeInsets.zero,
              ),
              child: Text(
                designs.isEmpty ? AppLocale.t('craft') : '${AppLocale.t('craft')} ▾',
                style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EnhanceSlotCard extends StatelessWidget {
  const _EnhanceSlotCard({required this.controller, required this.slot});
  final GameController controller;
  final EquipmentSlot slot;

  @override
  Widget build(BuildContext context) {
    final item = controller.sim.equipped[slot];
    if (item == null) {
      return Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: Text(
          '${AppLocale.t('slot_${slot.name}')}: ${AppLocale.t('empty')}',
          style: const TextStyle(color: Colors.white38, fontSize: 9),
        ),
      );
    }
    final isMax = item.enhanceLevel >= GearItem.maxEnhanceLevel;
    final costGold = GearItem.enhanceGoldCost(item.enhanceLevel);
    final costShards = GearItem.enhanceShardCost(item.enhanceLevel);
    final eco = controller.sim.economy;
    final pity = eco.enhancePity[slot.name] ?? 0;
    final chancePct = ((GearItem.enhanceBaseChance(item.enhanceLevel) +
                pity * 0.08)
            .clamp(0.0, 1.0) *
        100)
        .round();
    final canAfford =
        !isMax && eco.gold >= costGold && eco.shadowShards >= costShards;
    final c = Color(item.rarity.colorHex);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${AppLocale.t('slot_${slot.name}')} +${item.enhanceLevel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 9.5),
                ),
              ),
              Text(
                isMax ? 'MAX' : '$chancePct%',
                style: TextStyle(
                  color: isMax
                      ? SgTokens.emberGold
                      : (chancePct >= 65 ? SgTokens.success : const Color(0xFFFCA5A5)),
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          Text(
            isMax
                ? '+${GearItem.maxEnhanceLevel} • ${item.qualityPct}%'
                : '$costGold${AppLocale.t('gold_short')} • $costShards ${AppLocale.t('shards')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isMax
                  ? SgTokens.emberGold
                  : (canAfford ? SgTokens.success : const Color(0xFFFCA5A5)),
              fontSize: 8.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(
            height: 22,
            child: ElevatedButton(
              onPressed: canAfford
                  ? () => controller.send(GameCommand(
                        type: CommandType.enhanceSlot,
                        slot: slot,
                      ))
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orangeAccent,
                foregroundColor: Colors.black,
                disabledBackgroundColor: Colors.white12,
                padding: EdgeInsets.zero,
              ),
              child: Text(
                AppLocale.t('upgrade'),
                style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
