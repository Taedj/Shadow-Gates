import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/commands.dart';
import '../../core/models/engine_config.dart';
import '../../core/models/enums.dart';
import '../../core/systems/simulation.dart';
import '../../engine/game_controller.dart';
import '../../engine/sfx_service.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';
import 'hud_widgets.dart';

class _RadialActionData {
  const _RadialActionData({
    required this.actionId,
    required this.label,
    required this.accent,
    required this.onTap,
    this.iconAssetId,
    this.enabled = true,
    this.selected = false,
    this.cooldown = 0,
    this.cooldownMax = 1,
    this.notification = false,
    this.child,
    this.semanticValue,
  });

  final String actionId;
  final String label;
  final Color accent;
  final VoidCallback? onTap;
  final String? iconAssetId;
  final bool enabled;
  final bool selected;
  final double cooldown;
  final double cooldownMax;
  final bool notification;
  final Widget? child;
  final String? semanticValue;
}

/// Bottom-right asymmetric radial action cluster: one large contextual primary
/// action ringed by seven secondary circular actions. Geometry comes from
/// [HudLayout]; all gameplay calls route through [GameController].
class HudRadialCluster extends StatelessWidget {
  const HudRadialCluster({
    super.key,
    required this.controller,
    required this.layout,
    required this.onOpenGates,
    required this.onOpenCharacter,
    required this.onOpenForge,
    required this.onOpenShop,
    required this.onOpenQuests,
    required this.onTravel,
  });

  final GameController controller;
  final HudLayout layout;
  final VoidCallback onOpenGates;
  final ValueChanged<int> onOpenCharacter;
  final VoidCallback onOpenForge;
  final VoidCallback onOpenShop;
  final VoidCallback onOpenQuests;
  final ValueChanged<String> onTravel;

  @override
  Widget build(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    final labelScale = metrics.unit * (EngineConfig.active?.largeActionLabels == true ? 1.3 : 1);
    // Peaceful maps show only the contextual travel button.
    if (sim.phase == GamePhase.hub && !sim.canUseCombatActions) {
      if (sim.nearbyTravelDoor == null &&
          sim.nearbyEntrance == null &&
          sim.nearbyGuide == null) {
        return const SizedBox.shrink();
      }
      final primaryData = _hubPrimary();
      return SizedBox.fromSize(
        size: layout.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: layout.primaryRect,
              child: HudCircleButton(
                key: const Key('hud_primary_action'),
                actionId: primaryData.actionId,
                label: primaryData.label,
                tooltip: primaryData.label,
                iconAssetId: primaryData.iconAssetId,
                hitSize: metrics.primaryHitSize,
                visualSize: metrics.primaryDiameter,
                fontScale: labelScale,
                accent: primaryData.accent,
                enabled: primaryData.enabled,
                selected: primaryData.selected,
                cooldown: primaryData.cooldown,
                cooldownMax: primaryData.cooldownMax,
                notification: primaryData.notification,
                isPrimary: true,
                frameAssetId: HudLayoutSpec.assetPrimaryFrame,
                semanticValue: primaryData.semanticValue,
                showLabel: false,
                onTap: primaryData.onTap,
                child: primaryData.child,
              ),
            ),
          ],
        ),
      );
    }

    // Combat maps swap the primary action for Travel near a door.
    final isAtOverworldDoor =
        sim.phase == GamePhase.hub &&
        (sim.nearbyTravelDoor != null ||
            sim.nearbyEntrance != null ||
            sim.nearbyGuide != null);
    final primaryData = isAtOverworldDoor ? _hubPrimary() : _dungeonPrimary();
    final actions = _dungeonSecondaries(context);
    final secondaryData = EngineConfig.active?.hudPreset == 'reversed'
        ? actions.reversed.toList()
        : actions;

    final children = <Widget>[];
    final primaryAccent = primaryData.accent;
    children.add(
      Positioned.fromRect(
        rect: layout.primaryRect,
        child: HudCircleButton(
          key: const Key('hud_primary_action'),
          actionId: primaryData.actionId,
          label: primaryData.label,
          tooltip: primaryData.label,
          iconAssetId: primaryData.iconAssetId,
          hitSize: metrics.primaryHitSize,
          visualSize: metrics.primaryDiameter,
          fontScale: labelScale,
          accent: primaryAccent,
          enabled: primaryData.enabled,
          selected: primaryData.selected,
          cooldown: primaryData.cooldown,
          cooldownMax: primaryData.cooldownMax,
          notification: primaryData.notification,
          isPrimary: true,
          frameAssetId: HudLayoutSpec.assetPrimaryFrame,
          semanticValue: primaryData.semanticValue,
          showLabel: true,
          onTap: primaryData.onTap,
          child: primaryData.child,
        ),
      ),
    );

    final slots = layout.radialSlots;
    for (var i = 0; i < slots.length && i < secondaryData.length; i++) {
      final slot = slots[i];
      final data = secondaryData[i];
      children.add(
        Positioned.fromRect(
          rect: slot.rect,
          child: HudCircleButton(
            key: Key('hud_radial_${data.actionId}'),
            actionId: data.actionId,
            label: data.label,
            tooltip: data.label,
            iconAssetId: data.iconAssetId,
            hitSize: slot.hitSize,
            visualSize: slot.visualSize,
            fontScale: labelScale,
            accent: data.accent,
            enabled: data.enabled,
            selected: data.selected,
            cooldown: data.cooldown,
            cooldownMax: data.cooldownMax,
            notification: data.notification,
            frameAssetId: HudLayoutSpec.assetSecondaryFrame,
            semanticValue: data.semanticValue,
            showLabel: true,
            onTap: data.onTap,
            child: data.child,
          ),
        ),
      );
    }

    return SizedBox.fromSize(
      size: layout.size,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }

  _RadialActionData _hubPrimary() {
    final door = controller.sim.nearbyTravelDoor;
    final targetMap = door == null ? null : controller.sim.mapForTravel(door.targetMapId);
    if (door != null && targetMap != null) {
      return _RadialActionData(
        actionId: 'travel_door',
        label: targetMap.id == controller.sim.overworldRegionId
            ? AppLocale.t('map_travel_here', {'spawn': door.targetSpawnId})
            : AppLocale.t('map_travel_to', {'map': AppLocale.t(targetMap.nameKey)}),
        accent: SgTokens.spectralCyan,
        onTap: () => onTravel(door.id),
        child: const Icon(Icons.door_front_door_outlined),
      );
    }
    final gate = controller.sim.nearbyEntrance;
    if (gate == null && controller.sim.nearbyGuide != null) {
      return _RadialActionData(
        actionId: 'gate_guide',
        label: AppLocale.t('gate_guide'),
        accent: SgTokens.emberGold,
        onTap: onOpenGates,
        child: const Icon(Icons.explore_outlined),
      );
    }
    return _RadialActionData(
      actionId: 'enter_gate',
      label: [AppLocale.t('enter_gate'), ?gate?.rank.label].join(' '),
      iconAssetId: HudLayoutSpec.assetIconGate,
      accent: SgTokens.spectralCyan,
      semanticValue: 'primary',
      onTap: onOpenGates,
    );
  }

  _RadialActionData _dungeonPrimary() {
    final sim = controller.sim;
    final cooldown = sim.skillCooldowns[SkillId.slash] ?? 0.0;
    return _RadialActionData(
      actionId: 'slash',
      label: sim.skillLabel(SkillId.slash),
      iconAssetId: HudLayoutSpec.assetIconSlash,
      accent: SgTokens.spectralCyan,
      cooldown: cooldown,
      cooldownMax: sim.cooldownDuration(SkillId.slash),
      semanticValue: cooldown > 0 ? cooldown.toStringAsFixed(1) : 'ready',
      onTap: () {
        if (sim.hapticsEnabled) HapticFeedback.lightImpact();
        SfxService.tap();
        controller.send(
          const GameCommand(
            type: CommandType.skill,
            skill: SkillId.slash,
          ),
        );
      },
    );
  }

  List<_RadialActionData> _dungeonSecondaries(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    return [
      _RadialActionData(
        actionId: 'dash',
        label: sim.skillLabel(SkillId.dash),
        iconAssetId: HudLayoutSpec.assetIconDash,
        accent: const Color(0xFF38BDF8),
        cooldown: sim.skillCooldowns[SkillId.dash] ?? 0.0,
        cooldownMax: sim.cooldownDuration(SkillId.dash),
        onTap: () {
          if (sim.hapticsEnabled) HapticFeedback.lightImpact();
          controller.send(
            const GameCommand(type: CommandType.skill, skill: SkillId.dash),
          );
        },
      ),
      _RadialActionData(
        actionId: 'storm',
        label: sim.skillLabel(SkillId.storm),
        iconAssetId: HudLayoutSpec.assetIconStorm,
        accent: const Color(0xFFA855F7),
        cooldown: sim.skillCooldowns[SkillId.storm] ?? 0.0,
        cooldownMax: sim.cooldownDuration(SkillId.storm),
        onTap: () {
          if (sim.hapticsEnabled) HapticFeedback.mediumImpact();
          controller.send(
            const GameCommand(type: CommandType.skill, skill: SkillId.storm),
          );
        },
      ),
      _RadialActionData(
        actionId: 'domain',
        label: sim.skillLabel(SkillId.monarchBurst),
        iconAssetId: HudLayoutSpec.assetIconDomain,
        accent: SgTokens.arcaneViolet,
        cooldown: sim.skillCooldowns[SkillId.monarchBurst] ?? 0.0,
        cooldownMax: sim.cooldownDuration(SkillId.monarchBurst),
        onTap: () {
          if (sim.hapticsEnabled) HapticFeedback.heavyImpact();
          SfxService.alert();
          controller.send(
            const GameCommand(
              type: CommandType.skill,
              skill: SkillId.monarchBurst,
            ),
          );
        },
      ),
      _RadialActionData(
        actionId: 'arise',
        label: AppLocale.t('arise'),
        iconAssetId: HudLayoutSpec.assetIconArise,
        accent: const Color(0xFFC084FC),
        enabled: sim.canUseAriseButton,
        notification: sim.canAriseNearby,
        semanticValue: sim.canUseAriseButton ? 'available' : 'unavailable',
        onTap: sim.canUseAriseButton
            ? () {
                if (sim.hapticsEnabled) HapticFeedback.heavyImpact();
                SfxService.alert();
                controller.send(const GameCommand(type: CommandType.arise));
              }
            : null,
      ),
      _RadialActionData(
        actionId: 'auto',
        label: AppLocale.t('auto_btn'),
        iconAssetId: HudLayoutSpec.assetIconAuto,
        accent: SgTokens.success,
        selected: sim.autoBattleEnabled,
        semanticValue: sim.autoBattleEnabled ? 'on' : 'off',
        onTap: controller.toggleAutoBattle,
      ),
      _RadialActionData(
        actionId: 'hp_potion',
        label: AppLocale.t('hp_potion'),
        accent: SgTokens.bloodRed,
        enabled: sim.economy.hpPotions > 0,
        semanticValue: '${sim.economy.hpPotions}',
        child: _PotionFace(
          assetId: HudLayoutSpec.assetIconPotionHp,
          count: sim.economy.hpPotions,
          accent: SgTokens.bloodRed,
          visualSize: metrics.secondaryDiameter,
          fontScale: metrics.unit,
        ),
        onTap: sim.economy.hpPotions > 0
            ? () => controller.send(
                const GameCommand(type: CommandType.useHpPotion),
              )
            : null,
      ),
      _RadialActionData(
        actionId: 'mp_potion',
        label: AppLocale.t('mp_potion'),
        accent: SgTokens.manaCyan,
        enabled: sim.economy.mpPotions > 0,
        semanticValue: '${sim.economy.mpPotions}',
        child: _PotionFace(
          assetId: HudLayoutSpec.assetIconPotionMp,
          count: sim.economy.mpPotions,
          accent: SgTokens.manaCyan,
          visualSize: metrics.secondaryDiameter,
          fontScale: metrics.unit,
        ),
        onTap: sim.economy.mpPotions > 0
            ? () => controller.send(
                const GameCommand(type: CommandType.useMpPotion),
              )
            : null,
      ),
    ];
  }
}

class _PotionFace extends StatelessWidget {
  const _PotionFace({
    required this.assetId,
    required this.count,
    required this.accent,
    required this.visualSize,
    required this.fontScale,
  });

  final String assetId;
  final int count;
  final Color accent;
  final double visualSize;
  final double fontScale;

  @override
  Widget build(BuildContext context) {
    final iconSize = math.max(11.0, visualSize * 0.40);
    final enabled = count > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SgHudAssets.resolve(
          context,
          assetId,
          size: iconSize,
          accent: enabled ? accent : SgTokens.disabled,
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '$count',
            maxLines: 1,
            style: TextStyle(
              color: enabled ? SgTokens.parchment : SgTokens.disabled,
              fontSize: math.max(6.5, 8.4 * fontScale),
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ),
      ],
    );
  }
}
