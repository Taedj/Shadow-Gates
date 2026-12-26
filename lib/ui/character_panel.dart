import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../engine/game_controller.dart';
import 'system_theme.dart';

class CharacterPanel extends StatelessWidget {
  const CharacterPanel({
    super.key,
    required this.controller,
    required this.onClose,
    this.initialTab = 0,
  });

  final GameController controller;
  final VoidCallback onClose;
  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 580),
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(18),
          decoration: SystemTheme.systemBox(accent: SystemTheme.violet),
          child: DefaultTabController(
            length: 3,
            initialIndex: initialTab.clamp(0, 2),
            child: Column(
              children: [
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.person_outline, color: SystemTheme.violet, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${AppLocale.t('lv')}${sim.level} ${AppLocale.t('class_${sim.hunterClass.name}')}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${AppLocale.t('cp')} ${sim.powerScore}',
                      style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: onClose,
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                TabBar(
                  indicatorColor: SystemTheme.border,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white54,
                  tabs: [
                    Tab(text: AppLocale.t('tab_stats')),
                    Tab(text: AppLocale.t('tab_gear')),
                    Tab(text: AppLocale.t('tab_shadows')),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: TabBarView(
                    children: [
                      _StatsTab(controller: controller),
                      _GearTab(controller: controller),
                      _ShadowTab(controller: controller),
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

class _StatsTab extends StatelessWidget {
  const _StatsTab({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final rows = [
      (AppLocale.t('stat_str'), 'str', sim.baseStats.str, AppLocale.t('stat_str_desc')),
      (AppLocale.t('stat_agi'), 'agi', sim.baseStats.agi, AppLocale.t('stat_agi_desc')),
      (AppLocale.t('stat_vit'), 'vit', sim.baseStats.vit, AppLocale.t('stat_vit_desc')),
      (AppLocale.t('stat_int'), 'intl', sim.baseStats.intl, AppLocale.t('stat_int_desc')),
      (AppLocale.t('stat_per'), 'per', sim.baseStats.per, AppLocale.t('stat_per_desc')),
    ];

    return ListView(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${AppLocale.t('avail_points')}: ${sim.statPoints}',
                style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold),
              ),
              Text(
                '${AppLocale.t('atk')} ${sim.derived.attack.round()} • ${AppLocale.t('crit')} ${(sim.derived.critChance * 100).round()}% • ${AppLocale.t('shadows')} ${sim.derived.maxShadows}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              TextButton.icon(
                onPressed: () {
                  sim.respecStats();
                  controller.frameTick.value++;
                },
                icon: const Icon(Icons.replay, size: 14, color: SystemTheme.border),
                label: Text(
                  AppLocale.t('respec'),
                  style: const TextStyle(color: SystemTheme.border, fontSize: 11, fontWeight: FontWeight.w800),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  minimumSize: const Size(0, 24),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: Text(
                    r.$1,
                    style: const TextStyle(color: SystemTheme.border, fontWeight: FontWeight.w900),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text(
                    '${r.$3}',
                    style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  child: Text(r.$4, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ),
                IconButton(
                  onPressed: sim.statPoints > 0
                      ? () => controller.send(GameCommand(
                            type: CommandType.allocateStat,
                            statKey: r.$2,
                          ))
                      : null,
                  icon: const Icon(Icons.add_circle, color: SystemTheme.success),
                ),
              ],
            ),
          ),
        const Divider(color: Colors.white24),
        Text(
          AppLocale.t('class_evo'),
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in HunterClass.values)
              ChoiceChip(
                label: Text(AppLocale.t('class_${c.name}')),
                selected: sim.hunterClass == c,
                selectedColor: SystemTheme.violet.withValues(alpha: 0.45),
                backgroundColor: const Color(0xFF1E293B),
                labelStyle: const TextStyle(color: Colors.white, fontSize: 12),
                onSelected: (_) => controller.send(GameCommand(
                  type: CommandType.changeClass,
                  hunterClass: c,
                )),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          AppLocale.t('sub_evo_title'),
          style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final sub in SubEvolution.values)
              if (sub != SubEvolution.none)
                ChoiceChip(
                  label: Text(AppLocale.t('sub_${sub.name}')),
                  selected: sim.subEvolution == sub,
                  selectedColor: SystemTheme.border.withValues(alpha: 0.38),
                  backgroundColor: const Color(0xFF0F172A),
                  labelStyle: const TextStyle(color: Colors.white, fontSize: 11),
                  onSelected: (_) => controller.send(GameCommand(
                    type: CommandType.changeSubEvolution,
                    subEvolution: sub,
                  )),
                ),
          ],
        ),
        const Divider(color: Colors.white24),
        Text(
          AppLocale.t('skill_tree_title', {'p': '${sim.skillPoints}'}),
          style: const TextStyle(color: SystemTheme.gold, fontSize: 12, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final node in SkillNode.values) ...[
              Builder(builder: (_) {
                final rank = sim.skillRank(node);
                final maxed = rank >= 3;
                final canUpgrade = !maxed && sim.skillPoints > 0;
                final c = maxed
                    ? SystemTheme.gold
                    : (rank > 0 ? SystemTheme.border : Colors.white30);
                return Container(
                  width: 215,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: c.withValues(alpha: 0.7)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${AppLocale.t('node_${node.name}')} ($rank/3)',
                              style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 11.5),
                            ),
                            Text(
                              AppLocale.t('node_${node.name}_desc'),
                              style: const TextStyle(color: Colors.white60, fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: canUpgrade
                            ? () => controller.send(GameCommand(
                                  type: CommandType.upgradeSkillNode,
                                  skillNode: node,
                                ))
                            : null,
                        icon: Icon(
                          maxed ? Icons.verified : Icons.arrow_circle_up,
                          color: canUpgrade ? SystemTheme.success : c,
                          size: 20,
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
    );
  }
}

class _GearTab extends StatelessWidget {
  const _GearTab({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return ListView(
      children: [
        Text(
          '${AppLocale.t('gold')}: ${sim.economy.gold}   •   ${AppLocale.t('shadow_shards')}: ${sim.economy.shadowShards}',
          style: const TextStyle(color: SystemTheme.gold, fontWeight: FontWeight.bold, fontSize: 12),
        ),
        if (sim.activeSetBonusKeys.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final key in sim.activeSetBonusKeys)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: SystemTheme.violet.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: SystemTheme.violet.withValues(alpha: 0.7)),
                  ),
                  child: Text(
                    AppLocale.t(key),
                    style: const TextStyle(color: Color(0xFFE9D5FF), fontSize: 10.5, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Text(AppLocale.t('equipped'), style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        for (final slot in EquipmentSlot.values) ...[
          Builder(builder: (_) {
            final item = sim.equipped[slot];
            if (item == null) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('${AppLocale.t('slot_${slot.name}')}: ${AppLocale.t('empty')}', style: const TextStyle(color: Colors.white38)),
              );
            }
            final c = Color(item.rarity.colorHex);
            final displayName = AppLocale.itemDisplayName(
              slotName: item.slot.name,
              rarityName: item.rarity.name,
              fallback: item.name,
            );
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: c.withValues(alpha: 0.7)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$displayName  +${item.enhanceLevel}',
                          style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          '${AppLocale.t('slot_${slot.name}')} • ${AppLocale.t('cp')} ${item.powerScore}',
                          style: const TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => controller.send(GameCommand(
                      type: CommandType.enhanceSlot,
                      slot: slot,
                    )),
                    child: Text(AppLocale.t('enhance'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            );
          }),
        ],
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${AppLocale.t('inventory')} (${sim.inventory.length})',
              style: const TextStyle(color: Colors.white60, fontSize: 11, fontWeight: FontWeight.bold),
            ),
            if (sim.inventory.isNotEmpty)
              TextButton.icon(
                onPressed: () {
                  sim.equipBestGear();
                  controller.frameTick.value++;
                },
                icon: const Icon(Icons.auto_fix_high, size: 14, color: SystemTheme.gold),
                label: Text(
                  AppLocale.t('equip_best'),
                  style: const TextStyle(color: SystemTheme.gold, fontSize: 11, fontWeight: FontWeight.w800),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  minimumSize: const Size(0, 26),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (final item in sim.inventory) ...[
          Builder(builder: (_) {
            final current = sim.equipped[item.slot];
            final diff = current == null ? null : item.powerScore - current.powerScore;
            final diffText = diff == null
                ? ' (+${item.powerScore})'
                : (diff > 0 ? ' (+$diff)' : (diff < 0 ? ' ($diff)' : ' (=)'));
            final diffColor = (diff == null || diff > 0)
                ? SystemTheme.success
                : (diff < 0 ? SystemTheme.danger : Colors.white38);

            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF111827),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Color(item.rarity.colorHex).withValues(alpha: 0.55)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppLocale.itemDisplayName(
                            slotName: item.slot.name,
                            rarityName: item.rarity.name,
                            fallback: item.name,
                          ),
                          style: TextStyle(
                            color: Color(item.rarity.colorHex),
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        RichText(
                          text: TextSpan(
                            style: const TextStyle(color: Colors.white54, fontSize: 11),
                            children: [
                              TextSpan(
                                text: '${AppLocale.t('slot_${item.slot.name}')} • ${AppLocale.t('lv')}${item.level} • ${AppLocale.t('cp')} ${item.powerScore}',
                              ),
                              TextSpan(
                                text: diffText,
                                style: TextStyle(color: diffColor, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => controller.send(GameCommand(
                      type: CommandType.equipItem,
                      itemId: item.id,
                    )),
                    child: Text(AppLocale.t('equip'), style: const TextStyle(color: SystemTheme.success, fontSize: 11)),
                  ),
                  TextButton(
                    onPressed: () => controller.send(GameCommand(
                      type: CommandType.salvageItem,
                      itemId: item.id,
                    )),
                    child: Text(AppLocale.t('salvage'), style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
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

class _ShadowTab extends StatelessWidget {
  const _ShadowTab({required this.controller});
  final GameController controller;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    if (sim.shadows.isEmpty) {
      return Center(
        child: Text(
          AppLocale.t('no_shadows'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white60),
        ),
      );
    }
    return ListView.builder(
      itemCount: sim.shadows.length,
      itemBuilder: (_, i) {
        final s = sim.shadows[i];
        final next = s.tier.next;
        final c = Color(s.tier.auraColorHex);
        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: c.withValues(alpha: 0.65)),
          ),
          child: Row(
            children: [
              Icon(Icons.auto_awesome, color: c),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.name} • ${AppLocale.t('tier_${s.tier.name}')}',
                      style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    Text(
                      '${AppLocale.t('rank_word')} ${s.rank.label} • ${AppLocale.t('atk')} ${s.damage.round()} • ${AppLocale.t('hp')} ${s.maxHp.round()}',
                      style: const TextStyle(color: Colors.white60, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (next != null)
                ElevatedButton(
                  onPressed: () => controller.send(GameCommand(
                    type: CommandType.evolveShadow,
                    shadowId: s.id,
                  )),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  child: Text(
                    '${AppLocale.t('evolve')} (${next.shardCost}${next.abyssHeartCost > 0 ? '+${next.abyssHeartCost}♥' : ''})',
                    style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900),
                  ),
                )
              else
                Text(
                  AppLocale.t('max_tier'),
                  style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 11),
                ),
            ],
          ),
        );
      },
    );
  }
}
