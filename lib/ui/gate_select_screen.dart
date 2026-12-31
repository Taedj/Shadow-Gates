import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import '../core/models/commands.dart';
import '../core/models/economy.dart';
import '../core/models/enums.dart';
import '../core/models/engine_config.dart';
import '../core/systems/simulation.dart';
import '../engine/game_controller.dart';
import 'design_system.dart';
import 'system_theme.dart';

/// No-scroll landscape MMO Gate Selection panel showing Abyss Tower + all 7 Gates.
class GateSelectPanel extends StatelessWidget {
  const GateSelectPanel({
    super.key,
    this.entranceOnly = false,
    required this.controller,
    required this.onClose,
  });

  final GameController controller;
  final VoidCallback onClose;
  final bool entranceOnly;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final entrance = entranceOnly ? sim.nearbyEntrance : null;
    final guide = entranceOnly && entrance == null ? sim.nearbyGuide : null;
    final journal = !entranceOnly && sim.hasGateJournal;
    final compact = entranceOnly && guide == null;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 360 : 800, maxHeight: compact ? 252 : 364),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: SystemTheme.systemBox(accent: SgTokens.spectralCyan),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.blur_circular, color: SgTokens.spectralCyan, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppLocale.t(guide != null ? 'gate_guide' : journal ? 'gate_journal' : 'gate_selection'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF172554),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SgTokens.emberGold.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      '${AppLocale.t('keys')}: ${sim.economy.gateKeys}',
                      style: const TextStyle(
                        color: SgTokens.emberGold,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                    onPressed: onClose,
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (journal || guide != null)
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: ListView(
                          children: [
                            for (final gate in sim.gateDefinitions)
                              if (guide == null || (gate.guide?.enabled == true && gate.guide?.npcId == guide))
                                _GateDestination(
                                  definition: gate, controller: controller,
                                  offerRide: guide != null, onClose: onClose,
                                ),
                          ],
                        ),
                      ),
                      if (journal) ...[
                        const SizedBox(width: 12),
                        SizedBox(width: 162, child: _TowerTile(controller: controller, onClose: onClose)),
                      ],
                    ],
                  ),
                )
              else if (entranceOnly)
                Expanded(
                  child: entrance == null
                      ? Center(child: Text(AppLocale.t('gate_locked')))
                      : _GateTile(
                          rank: entrance.rank,
                          doorId: entrance.id,
                          controller: controller,
                          onClose: onClose,
                        ),
                )
              else
                Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          for (final rank in GateRank.values.take(4))
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(3.5),
                                child: _GateTile(
                                  rank: rank,
                                  controller: controller,
                                  onClose: onClose,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          for (final rank in GateRank.values.skip(4))
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(3.5),
                                child: _GateTile(
                                  rank: rank,
                                  controller: controller,
                                  onClose: onClose,
                                ),
                              ),
                            ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(3.5),
                              child: _TowerTile(
                                controller: controller,
                                onClose: onClose,
                              ),
                            ),
                          ),
                        ],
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

class _GateDestination extends StatelessWidget {
  const _GateDestination({
    required this.definition, required this.controller,
    required this.offerRide, required this.onClose,
  });

  final TimedEntrance definition;
  final GameController controller;
  final bool offerRide;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final rank = definition.rank;
    final gate = sim.activeEntrance(rank);
    final map = gate == null ? null : sim.mapForTravel(gate.map);
    final point = map?.spawnPoints[gate?.spawn];
    final unlocked = sim.isGateUnlocked(rank);
    final fare = offerRide ? definition.guide : null;
    final token = offerRide ? sim.guideQuote(rank) : null;
    final details = <String>[];
    if (!unlocked) {
      details.add(sim.gateLockSummary(rank));
    } else if (map == null || point == null) {
      details.add(AppLocale.t('gate_wait'));
    } else {
      details.add(AppLocale.t(map.nameKey));
      if (offerRide || sim.gateDiscovered(rank)) {
        details.add('(${point.x.toStringAsFixed(1)}, ${point.y.toStringAsFixed(1)})');
      } else {
        details.add(AppLocale.t('route_find'));
      }
      if (fare != null) {
        details.add(AppLocale.t('guide_keys', {'n': '${rank.keyCost}'}));
        if (!sim.canAffordGuide(fare)) details.add(AppLocale.t('guide_short'));
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: SystemTheme.systemBox(accent: Color(rank.colorHex)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${rank.label} · ${AppLocale.t('rank_${rank.name}')}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(details.join(' · '), style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          if (fare != null)
            FilledButton(
              key: ValueKey('guide_${rank.name}'),
              onPressed: token == null ? null : () {
                controller.send(GameCommand(type: CommandType.takeGuide, gateRank: rank, doorId: token));
                onClose();
              },
              child: Text(AppLocale.t('guide_fare', {
                'price': '${fare.price}', 'currency': AppLocale.t(fare.currency.name),
              })),
            ),
        ],
      ),
    );
  }
}

class _GateTile extends StatelessWidget {
  final String? doorId;

  const _GateTile({
    this.doorId,
    required this.rank,
    required this.controller,
    required this.onClose,
  });

  final GateRank rank;
  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final accent = Color(rank.colorHex);
    final odds = EconomyState.dungeonDropOdds(rank);
    final epicPct = ((odds[ItemRarity.epic] ?? 0) * 100).toStringAsFixed(0);
    final legPct = ((odds[ItemRarity.legendary] ?? 0) * 100).toStringAsFixed(1);
    final mythPct = ((odds[ItemRarity.mythic] ?? 0) * 100).toStringAsFixed(2);
    final canAfford = sim.economy.gateKeys >= rank.keyCost;
    final findEntrance = doorId == null && sim.requiresGateEntrance(rank);
    final unlocked = sim.isGateUnlocked(rank);
    final lockSummary = unlocked ? '' : sim.gateLockSummary(rank);
    final levelGap = rank.recommendedLevel - sim.level;
    final readyColor = !unlocked
        ? Colors.white38
        : (levelGap <= 0
              ? SgTokens.success
              : (levelGap <= 5 ? SgTokens.emberGold : SgTokens.bloodRed));

    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: unlocked ? 0.16 : 0.05),
            const Color(0xFF0A1020),
          ],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: unlocked ? accent.withValues(alpha: 0.7) : Colors.white12,
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: unlocked ? 0.2 : 0.07),
                  border: Border.all(
                    color: unlocked ? accent : Colors.white24,
                    width: 1.6,
                  ),
                ),
                child: unlocked
                    ? Text(
                        rank.label,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w900,
                          fontSize: rank == GateRank.red ? 8.5 : 12,
                        ),
                      )
                    : const Icon(Icons.lock, color: Colors.white54, size: 14),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocale.t('rank_${rank.name}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: unlocked ? Colors.white : Colors.white60,
                        fontWeight: FontWeight.w900,
                        fontSize: 10.5,
                      ),
                    ),
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: readyColor,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${AppLocale.t('rec_lv')} ${rank.recommendedLevel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: readyColor, fontSize: 9.0, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            !unlocked
                ? lockSummary
                : (rank == GateRank.red
                      ? AppLocale.t('affix_${sim.currentWeeklyAffix.name}')
                      : 'E $epicPct% • L $legPct% • M $mythPct%'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: !unlocked
                  ? const Color(0xFFFCA5A5)
                  : (rank == GateRank.red ? const Color(0xFFFCA5A5) : Colors.white70),
              fontSize: 8.6,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 26,
            child: ElevatedButton(
              onPressed: (unlocked && canAfford && !findEntrance)
                  ? () {
                      controller.send(GameCommand(
                        type: CommandType.enterGate,
                        gateRank: rank,
                        doorId: doorId,
                      ));
                      onClose();
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.black,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: Text(
                AppLocale.t(switch ((unlocked, findEntrance)) {
                  (false, _) => 'gate_locked',
                  (true, true) => 'route_find',
                  _ => rank.keyCost == 0 ? 'enter_free' : 'enter_key',
                }),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 9.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TowerTile extends StatelessWidget {
  const _TowerTile({required this.controller, required this.onClose});

  final GameController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF4C1D95).withValues(alpha: 0.72),
            const Color(0xFF0A1020),
          ],
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SgTokens.emberGold, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance, color: SgTokens.emberGold, size: 22),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocale.t('tower_title'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: SgTokens.emberGold,
                        fontWeight: FontWeight.w900,
                        fontSize: 10.5,
                      ),
                    ),
                    Text(
                      AppLocale.t('tower_best', {'f': '${sim.bestTowerFloor}'}),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 9.0),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Text(
            AppLocale.t('tower_desc'),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white60, fontSize: 8.5, height: 1.15),
          ),
          const SizedBox(height: 5),
          SizedBox(
            height: 26,
            child: ElevatedButton(
              onPressed: () {
                controller.send(const GameCommand(type: CommandType.enterTowerFloor));
                onClose();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: SgTokens.arcaneViolet,
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              ),
              child: Text(
                AppLocale.t('tower_enter', {'f': '${sim.currentTowerFloor}'}),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 9.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
