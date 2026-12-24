import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../core/models/quest.dart';
import '../core/systems/simulation.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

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
        constraints: const BoxConstraints(maxWidth: 740, maxHeight: 580),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(18),
          decoration: SystemTheme.systemBox(accent: Colors.orangeAccent),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.hardware, color: Colors.orangeAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLocale.t('forge_title'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${eco.gold}${AppLocale.t('gold_short')} • ${eco.shadowShards} ${AppLocale.t('shards')}',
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
                  color: const Color(0xFF431407).withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orangeAccent.withValues(alpha: 0.5)),
                ),
                child: Text(
                  AppLocale.t('forge_desc'),
                  style: const TextStyle(color: Color(0xFFFED7AA), fontSize: 11.5),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final k in ResourceKind.values)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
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
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView(
                  children: [
                    Text(
                      AppLocale.t('guaranteed_craft'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final rarity in [ItemRarity.epic, ItemRarity.legendary, ItemRarity.mythic])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: _CraftCard(
                                rarity: rarity,
                                shards: GameSimulation.craftShardCost(rarity),
                                gold: GameSimulation.craftGoldCost(rarity),
                                canAfford: eco.shadowShards >= GameSimulation.craftShardCost(rarity) &&
                                    eco.gold >= GameSimulation.craftGoldCost(rarity),
                                onCraft: () => controller.send(GameCommand(
                                  type: CommandType.craftGuaranteedGear,
                                  targetRarity: rarity,
                                )),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocale.t('bulk_salvage'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final r in [ItemRarity.common, ItemRarity.uncommon, ItemRarity.rare])
                          OutlinedButton.icon(
                            onPressed: () => controller.send(GameCommand(
                              type: CommandType.salvageByRarity,
                              targetRarity: r,
                            )),
                            icon: Icon(Icons.recycling, size: 16, color: Color(r.colorHex)),
                            label: Text('${AppLocale.t('salvage_le')} ${AppLocale.t('rarity_${r.name}')}'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Color(r.colorHex),
                              side: BorderSide(color: Color(r.colorHex).withValues(alpha: 0.65)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocale.t('refine_title'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            sim.refineScrapToSilver();
                            controller.frameTick.value++;
                          },
                          icon: const Icon(Icons.monetization_on_outlined, size: 15, color: Color(0xFFCBD5E1)),
                          label: Text(AppLocale.t('refine_scrap'), style: const TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE2E8F0),
                            side: const BorderSide(color: Color(0xFF94A3B8)),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            sim.refineRareMatToShards();
                            controller.frameTick.value++;
                          },
                          icon: const Icon(Icons.auto_awesome, size: 15, color: SystemTheme.violet),
                          label: Text(AppLocale.t('refine_essence'), style: const TextStyle(fontSize: 11)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE9D5FF),
                            side: const BorderSide(color: SystemTheme.violet),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocale.t('potions_section'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => controller.send(const GameCommand(
                            type: CommandType.craftPotion,
                            isHpPotion: true,
                          )),
                          icon: const Icon(Icons.local_hospital, size: 16, color: SystemTheme.success),
                          label: Text(
                            '${AppLocale.t('brew')} ${AppLocale.t('hp_potion')} (${eco.hpPotions}) • 1 ${AppLocale.t('res_manaHerb')} + 30${AppLocale.t('silver_short')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SystemTheme.success,
                            side: const BorderSide(color: SystemTheme.success),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => controller.send(const GameCommand(
                            type: CommandType.craftPotion,
                            isHpPotion: false,
                          )),
                          icon: const Icon(Icons.water_drop, size: 16, color: SystemTheme.border),
                          label: Text(
                            '${AppLocale.t('brew')} ${AppLocale.t('mp_potion')} (${eco.mpPotions}) • 1 ${AppLocale.t('res_manaHerb')} + 30${AppLocale.t('silver_short')}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: SystemTheme.border,
                            side: const BorderSide(color: SystemTheme.border),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${AppLocale.t('res_manaHerb')}: ${eco.materials[ResourceKind.manaHerb] ?? 0}   •   ${AppLocale.t('silver')}: ${eco.silver}',
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppLocale.t('enhance_slots'),
                      style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    for (final slot in EquipmentSlot.values) ...[
                      Builder(builder: (_) {
                        final item = sim.equipped[slot];
                        if (item == null) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text('${AppLocale.t('slot_${slot.name}')}: ${AppLocale.t('empty')}', style: const TextStyle(color: Colors.white38)),
                          );
                        }
                        final costGold = 45 + item.enhanceLevel * 35;
                        final costShards = 2 + item.enhanceLevel * 2;
                        final c = Color(item.rarity.colorHex);
                        final displayName = AppLocale.itemDisplayName(
                          slotName: item.slot.name,
                          rarityName: item.rarity.name,
                          fallback: item.name,
                        );
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: c.withValues(alpha: 0.6)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '$displayName  +${item.enhanceLevel}',
                                  style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13),
                                ),
                              ),
                              Text(
                                '$costGold${AppLocale.t('gold_short')} • $costShards ${AppLocale.t('shards')}  ',
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                              ElevatedButton(
                                onPressed: () => controller.send(GameCommand(
                                  type: CommandType.enhanceSlot,
                                  slot: slot,
                                )),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.orangeAccent,
                                  foregroundColor: Colors.black,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                ),
                                child: Text(AppLocale.t('upgrade'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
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
  final VoidCallback onCraft;

  @override
  Widget build(BuildContext context) {
    final c = Color(rarity.colorHex);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          Text(
            AppLocale.t('rarity_${rarity.name}'),
            style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Text(
            '$shards ${AppLocale.t('shards')}\n$gold${AppLocale.t('gold_short')}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: canAfford ? onCraft : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: c,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 6),
              ),
              child: Text(AppLocale.t('craft'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
            ),
          ),
        ],
      ),
    );
  }
}
