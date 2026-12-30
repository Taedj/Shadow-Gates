import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../core/models/game_catalog.dart';
import '../core/models/item.dart';
import '../core/models/shadow_unit.dart';
import '../engine/game_controller.dart';
import 'hud/hud_assets.dart';
import 'design_system.dart';
import 'system_theme.dart';

/// MMO-grade landscape Character Panel with zero-scroll Stats/Class dashboard,
/// human-body paper-doll equipment slots, and grid Shadow Army view.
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
        constraints: const BoxConstraints(maxWidth: 820, maxHeight: 382),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: SystemTheme.systemBox(accent: SgTokens.arcaneViolet),
          child: DefaultTabController(
            length: 3,
            initialIndex: initialTab.clamp(0, 2),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_outline, color: SgTokens.arcaneViolet, size: 17),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${AppLocale.t('lv')}${sim.level} ${sim.className}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: SgTokens.emberGold.withValues(alpha: 0.5)),
                      ),
                      child: Text(
                        '${AppLocale.t('cp')} ${sim.powerScore}  •  ${sim.economy.gold}${AppLocale.t('gold_short')}  •  ${sim.economy.shadowShards} ${AppLocale.t('shards')}',
                        style: const TextStyle(
                          color: SgTokens.emberGold,
                          fontWeight: FontWeight.w800,
                          fontSize: 10,
                        ),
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
                    indicatorColor: SgTokens.spectralCyan,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white54,
                    labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                    tabs: [
                      Tab(text: AppLocale.t('tab_stats')),
                      Tab(text: AppLocale.t('tab_gear')),
                      Tab(text: AppLocale.t('tab_shadows')),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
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

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left column: Core stats + summary + respec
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
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${AppLocale.t('avail_points')}: ${sim.statPoints}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: SgTokens.emberGold, fontWeight: FontWeight.w900, fontSize: 11),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () {
                        sim.respecStats();
                        controller.frameTick.value++;
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.replay, size: 12, color: SgTokens.spectralCyan),
                          const SizedBox(width: 3),
                          Text(
                            AppLocale.t('respec'),
                            style: const TextStyle(
                              color: SgTokens.spectralCyan,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${AppLocale.t('atk')} ${sim.derived.attack.round()} • ${AppLocale.t('crit')} ${(sim.derived.critChance * 100).round()}% • ${AppLocale.t('shadows')} ${sim.derived.maxShadows}',
                  style: const TextStyle(color: Colors.white60, fontSize: 9.5),
                ),
                const Divider(color: Colors.white12, height: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final r in rows)
                        Row(
                          children: [
                            SizedBox(
                              width: 38,
                              child: Text(
                                r.$1,
                                style: const TextStyle(
                                  color: SgTokens.spectralCyan,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                            SizedBox(
                              width: 32,
                              child: Text(
                                '${r.$3}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                r.$4,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Colors.white54, fontSize: 9.5),
                              ),
                            ),
                            SizedBox(
                              width: 28,
                              height: 28,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                onPressed: sim.statPoints > 0
                                    ? () => controller.send(GameCommand(
                                          type: CommandType.allocateStat,
                                          statKey: r.$2,
                                        ))
                                    : null,
                                icon: Icon(
                                  Icons.add_circle,
                                  size: 20,
                                  color: sim.statPoints > 0 ? SgTokens.success : Colors.white24,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        // Right column: Class + Sub-Evolution + 2×3 Skill Tree grid
        Expanded(
          flex: 6,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF0A1020),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white12),
            ),
            // Scroll the whole section if wrapped class choices use extra rows.
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Text(
                  '${AppLocale.t('class_evo')} (Lv.10)',
                  style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 4,
                  runSpacing: 3,
                  children: [
                    for (final c in HunterClass.values)
                      _MiniChip(
                        label: AppLocale.t('class_${c.name}'),
                        selected: sim.hunterClass == c && sim.classDesign == null,
                        color: (c == HunterClass.novice || sim.level >= 10)
                            ? SgTokens.arcaneViolet
                            : Colors.white24,
                        onTap: () => controller.send(GameCommand(
                          type: CommandType.changeClass,
                          hunterClass: c,
                        )),
                      ),
                    for (final entry in (GameCatalog.active?.classes ?? const <String, ClassDesign>{}).entries)
                      _MiniChip(
                        label: '${entry.value.name.localized(AppLocale.isAr)} · '
                            '${AppLocale.t('lv')}${entry.value.unlockLevel} · '
                            '${AppLocale.t('atk')} +${entry.value.attackPct}%',
                        selected: sim.classDesign == entry.value,
                        color: sim.level >= entry.value.unlockLevel
                            ? SgTokens.arcaneViolet : Colors.white24,
                        onTap: () => controller.send(GameCommand(
                          type: CommandType.changeClass,
                          hunterClass: entry.value.base,
                          designId: entry.key,
                        )),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${AppLocale.t('sub_evo_title')} (Lv.40)',
                  style: const TextStyle(color: Colors.white70, fontSize: 9.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 4,
                  runSpacing: 3,
                  children: [
                    for (final sub in SubEvolution.values)
                      if (sub != SubEvolution.none)
                        _MiniChip(
                          label: AppLocale.t('sub_${sub.name}'),
                          selected: sim.subEvolution == sub,
                          color: sim.level >= 40
                              ? SgTokens.spectralCyan
                              : Colors.white24,
                          onTap: () => controller.send(GameCommand(
                            type: CommandType.changeSubEvolution,
                            subEvolution: sub,
                          )),
                        ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 8),
                Text(
                  AppLocale.t('skill_tree_title', {'p': '${sim.skillPoints}'}),
                  style: const TextStyle(color: SgTokens.emberGold, fontSize: 9.5, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 3),
                GridView.count(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 4,
                  mainAxisExtent: 56,
                  children: [
                    for (final node in SkillNode.values)
                      _SkillNodeTile(controller: controller, node: node),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniChip extends StatelessWidget {
  const _MiniChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.35) : const Color(0xFF141E33),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? color : Colors.white12,
            width: selected ? 1.2 : 0.8,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? Colors.white : Colors.white70,
            fontSize: 9.2,
            fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _SkillNodeTile extends StatelessWidget {
  const _SkillNodeTile({required this.controller, required this.node});

  final GameController controller;
  final SkillNode node;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final rank = sim.effectiveSkillRank(node);
    final limit = sim.classSkillLimit(node);
    final prerequisite = sim.missingPrerequisite(node);
    final inactiveRanks = sim.skillRank(node) - rank;
    final percent = node.perRankPercent;
    final description = inactiveRanks > 0
        ? AppLocale.t('skill_inactive_ranks', {'n': '$inactiveRanks'})
        : AppLocale.t('node_${node.name}_desc', {
            if (percent != null)
              'pct': percent == percent.truncate() ? '${percent.toInt()}' : '$percent',
          });
    final maxed = rank >= limit;
    final canUpgrade = !maxed && prerequisite == null && sim.skillPoints > 0;
    final c = maxed
        ? SgTokens.emberGold
        : (rank > 0 ? SgTokens.spectralCyan : Colors.white30);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: c.withValues(alpha: 0.65)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${AppLocale.t('node_${node.name}')} ($rank/$limit)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 9.0),
                ),
                Text(
                  prerequisite == null || maxed ? description : AppLocale.t(
                    'skill_prerequisite', {'node': AppLocale.t('node_${prerequisite.name}')},
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 8.0),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              key: ValueKey('upgrade_${node.name}'),
              padding: EdgeInsets.zero,
              onPressed: canUpgrade
                  ? () => controller.send(GameCommand(
                        type: CommandType.upgradeSkillNode,
                        skillNode: node,
                      ))
                  : null,
              icon: Icon(
                maxed ? Icons.verified : Icons.arrow_circle_up,
                color: canUpgrade ? SgTokens.success : c,
                size: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Human-body Paper-Doll equipment view with slot inspector strip + inventory grid.
class _GearTab extends StatefulWidget {
  const _GearTab({required this.controller});
  final GameController controller;

  @override
  State<_GearTab> createState() => _GearTabState();
}

class _GearTabState extends State<_GearTab> {
  EquipmentSlot _selectedSlot = EquipmentSlot.weapon;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final sim = controller.sim;
    final selectedItem = sim.equipped[_selectedSlot];
    final costGold = selectedItem == null ? 0 : 45 + selectedItem.enhanceLevel * 35;
    final costShards = selectedItem == null ? 0 : 2 + selectedItem.enhanceLevel * 2;
    final canAfford = selectedItem != null &&
        sim.economy.gold >= costGold &&
        sim.economy.shadowShards >= costShards;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Left column: Human-body silhouette with 6 equipment slots + inspector strip
        Expanded(
          flex: 5,
          child: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: const RadialGradient(
                center: Alignment(0, -0.1),
                radius: 0.9,
                colors: [Color(0xFF1A1035), Color(0xFF0A1020)],
              ),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: SgTokens.arcaneViolet.withValues(alpha: 0.45)),
            ),
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final h = constraints.maxHeight;
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(painter: _PaperDollPainter()),
                          ),
                          // Left side slots: Weapon, Cloak, Relic
                          Positioned(
                            left: w * 0.02,
                            top: h * 0.04,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.weapon,
                              icon: Icons.colorize,
                              selected: _selectedSlot == EquipmentSlot.weapon,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.weapon),
                            ),
                          ),
                          Positioned(
                            left: w * 0.02,
                            top: h * 0.37,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.cloak,
                              icon: Icons.checkroom,
                              selected: _selectedSlot == EquipmentSlot.cloak,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.cloak),
                            ),
                          ),
                          Positioned(
                            left: w * 0.02,
                            bottom: h * 0.04,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.relic,
                              icon: Icons.auto_awesome,
                              selected: _selectedSlot == EquipmentSlot.relic,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.relic),
                            ),
                          ),
                          // Right side slots: Amulet, Armor, Ring
                          Positioned(
                            right: w * 0.02,
                            top: h * 0.04,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.amulet,
                              icon: Icons.workspace_premium,
                              selected: _selectedSlot == EquipmentSlot.amulet,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.amulet),
                            ),
                          ),
                          Positioned(
                            right: w * 0.02,
                            top: h * 0.37,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.armor,
                              icon: Icons.shield_outlined,
                              selected: _selectedSlot == EquipmentSlot.armor,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.armor),
                            ),
                          ),
                          Positioned(
                            right: w * 0.02,
                            bottom: h * 0.04,
                            child: _PaperDollSlot(
                              controller: controller,
                              slot: EquipmentSlot.ring,
                              icon: Icons.trip_origin,
                              selected: _selectedSlot == EquipmentSlot.ring,
                              onSelect: () => setState(() => _selectedSlot = EquipmentSlot.ring),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                // Compact selected-slot inspector strip (cost preview + Enhance)
                Container(
                  margin: const EdgeInsets.only(top: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xEE0F172A),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: selectedItem == null
                          ? Colors.white12
                          : Color(selectedItem.rarity.colorHex).withValues(alpha: 0.65),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selectedItem == null
                                  ? '${AppLocale.t('slot_${_selectedSlot.name}')}: ${AppLocale.t('empty')}'
                                  : '${selectedItem.displayName} +${selectedItem.enhanceLevel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: selectedItem == null
                                    ? Colors.white54
                                    : Color(selectedItem.rarity.colorHex),
                                fontSize: 9.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (selectedItem != null)
                              Text(
                                '${AppLocale.t('cp')} ${selectedItem.powerScore} • $costGold${AppLocale.t('gold_short')} • $costShards ${AppLocale.t('shards')}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: canAfford ? Colors.white70 : const Color(0xFFFCA5A5),
                                  fontSize: 8.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 24,
                        child: ElevatedButton(
                          onPressed: canAfford
                              ? () => controller.send(GameCommand(
                                    type: CommandType.enhanceSlot,
                                    slot: _selectedSlot,
                                  ))
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SgTokens.spectralCyan,
                            foregroundColor: Colors.black,
                            disabledBackgroundColor: Colors.white12,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: Text(
                            AppLocale.t('enhance'),
                            style: const TextStyle(fontSize: 8.8, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (sim.activeSetBonusKeys.isNotEmpty || sim.activeGearSets.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 2,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final label in [
                          ...sim.activeSetBonusKeys.map((key) => AppLocale.t(key)),
                          for (final set in sim.activeGearSets)
                            '${set.name.localized(AppLocale.isAr)} · ${AppLocale.isAr ? 'دفاع' : 'DEF'} +${set.defensePct}%',
                        ])
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: SgTokens.arcaneViolet.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: SgTokens.arcaneViolet.withValues(alpha: 0.7)),
                            ),
                            child: Text(
                              label,
                              style: const TextStyle(
                                color: Color(0xFFE9D5FF),
                                fontSize: 8.5,
                                fontWeight: FontWeight.w800,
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
        const SizedBox(width: 8),
        // Right column: Inventory grid + Equip Best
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
              children: [
                Row(
                  children: [
                    Text(
                      '${AppLocale.t('inventory')} (${sim.inventory.length})',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (sim.inventory.isNotEmpty)
                      SizedBox(
                        height: 24,
                        child: TextButton.icon(
                          onPressed: () {
                            sim.equipBestGear();
                            controller.frameTick.value++;
                          },
                          icon: const Icon(Icons.auto_fix_high, size: 13, color: SgTokens.emberGold),
                          label: Text(
                            AppLocale.t('equip_best'),
                            style: const TextStyle(
                              color: SgTokens.emberGold,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            minimumSize: Size.zero,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: sim.inventory.isEmpty
                      ? Center(
                          child: Text(
                            AppLocale.t('empty'),
                            style: const TextStyle(color: Colors.white38, fontSize: 11),
                          ),
                        )
                      : GridView.builder(
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 5,
                            crossAxisSpacing: 5,
                            childAspectRatio: 2.35,
                          ),
                          itemCount: sim.inventory.length,
                          itemBuilder: (_, idx) {
                            final item = sim.inventory[idx];
                            final current = sim.equipped[item.slot];
                            return _InventoryCard(
                              controller: controller,
                              item: item,
                              current: current,
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PaperDollSlot extends StatelessWidget {
  const _PaperDollSlot({
    required this.controller,
    required this.slot,
    required this.icon,
    required this.selected,
    required this.onSelect,
  });

  final GameController controller;
  final EquipmentSlot slot;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final item = controller.sim.equipped[slot];
    final c = item == null ? Colors.white24 : Color(item.rarity.colorHex);
    return InkWell(
      onTap: onSelect,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 94,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF172554) : const Color(0xEE0F172A),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? SgTokens.spectralCyan : c.withValues(alpha: item == null ? 0.35 : 0.9),
            width: selected ? 1.8 : 1.2,
          ),
          boxShadow: selected
              ? [BoxShadow(color: SgTokens.spectralCyan.withValues(alpha: 0.35), blurRadius: 8)]
              : (item == null
                  ? null
                  : [BoxShadow(color: c.withValues(alpha: 0.22), blurRadius: 6)]),
        ),
        child: Row(
          children: [
            SgHudAssets.resolve(context, 'icon.slot.${slot.name}',
                size: 17, accent: c, child: Icon(icon, color: c, size: 17)),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocale.t('slot_${slot.name}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white60, fontSize: 8.2, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    item == null
                        ? AppLocale.t('empty')
                        : '+${item.enhanceLevel} • ${item.powerScore}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c, fontSize: 9.2, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperDollPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final s = (size.height * 0.82).clamp(90.0, 190.0);

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          SgTokens.arcaneViolet.withValues(alpha: 0.28),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: s * 0.55));
    canvas.drawCircle(Offset(cx, cy), s * 0.55, glow);

    final fill = Paint()..color = const Color(0xFF1E293B).withValues(alpha: 0.82);
    final stroke = Paint()
      ..color = SgTokens.spectralCyan.withValues(alpha: 0.52)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Head
    final headR = s * 0.11;
    final headCenter = Offset(cx, cy - s * 0.36);
    canvas.drawCircle(headCenter, headR, fill);
    canvas.drawCircle(headCenter, headR, stroke);

    // Torso
    final torso = Path()
      ..moveTo(cx - s * 0.16, cy - s * 0.20)
      ..lineTo(cx + s * 0.16, cy - s * 0.20)
      ..lineTo(cx + s * 0.11, cy + s * 0.10)
      ..lineTo(cx - s * 0.11, cy + s * 0.10)
      ..close();
    canvas.drawPath(torso, fill);
    canvas.drawPath(torso, stroke);

    // Arms
    final leftArm = Path()
      ..moveTo(cx - s * 0.16, cy - s * 0.18)
      ..lineTo(cx - s * 0.26, cy + s * 0.08)
      ..lineTo(cx - s * 0.20, cy + s * 0.10)
      ..lineTo(cx - s * 0.12, cy - s * 0.08)
      ..close();
    final rightArm = Path()
      ..moveTo(cx + s * 0.16, cy - s * 0.18)
      ..lineTo(cx + s * 0.26, cy + s * 0.08)
      ..lineTo(cx + s * 0.20, cy + s * 0.10)
      ..lineTo(cx + s * 0.12, cy - s * 0.08)
      ..close();
    canvas.drawPath(leftArm, fill);
    canvas.drawPath(leftArm, stroke);
    canvas.drawPath(rightArm, fill);
    canvas.drawPath(rightArm, stroke);

    // Legs
    final leftLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - s * 0.10, cy + s * 0.12, s * 0.08, s * 0.30),
      const Radius.circular(6),
    );
    final rightLeg = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx + s * 0.02, cy + s * 0.12, s * 0.08, s * 0.30),
      const Radius.circular(6),
    );
    canvas.drawRRect(leftLeg, fill);
    canvas.drawRRect(leftLeg, stroke);
    canvas.drawRRect(rightLeg, fill);
    canvas.drawRRect(rightLeg, stroke);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _InventoryCard extends StatelessWidget {
  const _InventoryCard({
    required this.controller,
    required this.item,
    required this.current,
  });

  final GameController controller;
  final GearItem item;
  final GearItem? current;

  @override
  Widget build(BuildContext context) {
    final c = Color(item.rarity.colorHex);
    final diff = current == null ? null : item.powerScore - current!.powerScore;
    final diffText = diff == null
        ? '+${item.powerScore}'
        : (diff > 0 ? '+$diff' : (diff < 0 ? '$diff' : '='));
    final diffColor = (diff == null || diff > 0)
        ? SgTokens.success
        : (diff < 0 ? SystemTheme.danger : Colors.white38);

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF111827),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c.withValues(alpha: 0.65)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 9.5),
                ),
              ),
              Text(
                diffText,
                style: TextStyle(color: diffColor, fontWeight: FontWeight.w900, fontSize: 9.0),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${AppLocale.t('slot_${item.slot.name}')} • ${AppLocale.t('cp')} ${item.powerScore}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white54, fontSize: 8.2),
                ),
              ),
              InkWell(
                onTap: () => controller.send(GameCommand(
                  type: CommandType.equipItem,
                  itemId: item.id,
                )),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  child: Text(
                    AppLocale.t('equip'),
                    style: const TextStyle(color: SgTokens.success, fontSize: 9, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
              InkWell(
                onTap: () => controller.send(GameCommand(
                  type: CommandType.salvageItem,
                  itemId: item.id,
                )),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  child: Text(
                    AppLocale.t('salvage'),
                    style: const TextStyle(color: Colors.orangeAccent, fontSize: 9, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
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
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Compact formation & army command strip (fits landscape phones without scroll).
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in ShadowFormation.values) ...[
                ChoiceChip(
                  label: Text(
                    AppLocale.t('sh_form_${f.name}'),
                    style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800),
                  ),
                  selected: sim.shadowFormation == f,
                  onSelected: (_) {
                    sim.shadowFormation = f;
                    controller.frameTick.value++;
                  },
                  selectedColor: const Color(0xFF7C3AED),
                  backgroundColor: const Color(0xFF0A1020),
                  labelStyle: TextStyle(
                    color: sim.shadowFormation == f ? Colors.white : Colors.white70,
                  ),
                  visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                const SizedBox(width: 4),
              ],
              if (sim.canUseCombatActions) ...[
                const SizedBox(width: 4),
                SizedBox(
                  height: 24,
                  child: ElevatedButton(
                    key: const Key('shadow_summon_all'),
                    onPressed: () => controller.send(
                      const GameCommand(type: CommandType.summonAllShadows),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(
                      '${AppLocale.t('sh_summon_all')} (-15%)',
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  height: 24,
                  child: OutlinedButton(
                    key: const Key('shadow_recall_all'),
                    onPressed: () => controller.send(
                      const GameCommand(type: CommandType.recallAllShadows),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFC084FC),
                      side: const BorderSide(color: Color(0xFF7C3AED)),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: Text(
                      AppLocale.t('sh_recall_all'),
                      style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
              if (sim.bossEssence > 0) ...[
                const SizedBox(width: 6),
                Text(
                  AppLocale.t('sh_boss_essence', {'c': '${sim.bossEssence}'}),
                  style: const TextStyle(
                    color: Color(0xFFFACC15),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: 2.05,
            ),
            itemCount: sim.shadows.length,
            itemBuilder: (_, i) {
              final s = sim.shadows[i];
              final next = s.tier.next;
              final c = Color(s.tier.auraColorHex);
              final statusColor = s.deployed
                  ? const Color(0xFF4ADE80)
                  : (s.isOnReviveCooldown
                      ? const Color(0xFFF59E0B)
                      : Colors.white38);
              return Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A1020),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: s.deployed ? const Color(0xFF4ADE80) : c.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${s.name} · ${AppLocale.t('lv')}${s.shadowLevel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 9.5),
                          ),
                        ),
                        InkWell(
                          key: Key('shadow_dismiss_${s.id}'),
                          onTap: () => controller.send(GameCommand(
                            type: CommandType.dismissShadow,
                            shadowId: s.id,
                          )),
                          child: Tooltip(
                            message: '${AppLocale.t('sh_dismiss_tip')} (+${s.dismissShardValue})',
                            child: const Icon(Icons.close, color: Colors.white38, size: 13),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${s.role.name} • ${AppLocale.t('atk')} ${s.damage.round()} • ${AppLocale.t('hp')} ${s.hp.round()}/${s.maxHp.round()}'
                      '${s.isOnReviveCooldown ? ' • ${s.reviveTimer.ceil()}s' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white60, fontSize: 8.3),
                    ),
                    Row(
                      children: [
                        if (sim.canUseCombatActions) ...[
                          Expanded(
                            child: SizedBox(
                              height: 21,
                              child: OutlinedButton(
                                key: Key('shadow_toggle_${s.id}'),
                                onPressed: () => controller.send(GameCommand(
                                  type: s.deployed
                                      ? CommandType.recallShadow
                                      : CommandType.summonShadow,
                                  shadowId: s.id,
                                )),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: s.deployed
                                      ? const Color(0xFFFB923C)
                                      : const Color(0xFF4ADE80),
                                  side: BorderSide(
                                    color: s.deployed
                                        ? const Color(0xFFFB923C)
                                        : const Color(0xFF4ADE80),
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                                child: Text(
                                  s.deployed
                                      ? AppLocale.t('sh_recall')
                                      : '${AppLocale.t('sh_summon')} (${s.summonManaCost})',
                                  style: const TextStyle(fontSize: 8.2, fontWeight: FontWeight.w900),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                        ],
                        Expanded(
                          child: SizedBox(
                            height: 21,
                            child: next != null
                                ? ElevatedButton(
                                    onPressed: () => controller.send(GameCommand(
                                      type: CommandType.evolveShadow,
                                      shadowId: s.id,
                                    )),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: c,
                                      foregroundColor: Colors.black,
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: Text(
                                      '${AppLocale.t('evolve')} (${next.shardCost}${next.abyssHeartCost > 0 ? '+${next.abyssHeartCost}♥' : ''})',
                                      style: const TextStyle(fontSize: 8.2, fontWeight: FontWeight.w900),
                                    ),
                                  )
                                : Center(
                                    child: Text(
                                      AppLocale.t('max_tier'),
                                      style: TextStyle(color: c, fontWeight: FontWeight.w900, fontSize: 8.5),
                                    ),
                                  ),
                          ),
                        ),
                      ],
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
