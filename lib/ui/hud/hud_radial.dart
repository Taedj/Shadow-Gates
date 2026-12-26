import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/commands.dart';
import '../../core/models/enums.dart';
import '../../core/models/world_map.dart';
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
    final primaryData = sim.phase == GamePhase.hub
        ? _hubPrimary()
        : _dungeonPrimary();
    final secondaryData = sim.phase == GamePhase.hub
        ? _hubSecondaries()
        : _dungeonSecondaries(context);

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
          fontScale: metrics.unit,
          accent: primaryAccent,
          enabled: primaryData.enabled,
          selected: primaryData.selected,
          cooldown: primaryData.cooldown,
          cooldownMax: primaryData.cooldown,
          notification: primaryData.notification,
          isPrimary: true,
          frameAssetId: HudLayoutSpec.assetPrimaryFrame,
          semanticValue: primaryData.semanticValue,
          showLabel: sim.phase != GamePhase.hub,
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
            fontScale: metrics.unit,
            accent: data.accent,
            enabled: data.enabled,
            selected: data.selected,
            cooldown: data.cooldown,
            cooldownMax: data.cooldown,
            notification: data.notification,
            frameAssetId: HudLayoutSpec.assetSecondaryFrame,
            semanticValue: data.semanticValue,
            showLabel: sim.phase != GamePhase.hub,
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
    final targetMap = worldMaps[door?.targetMapId];
    if (door != null && targetMap != null) {
      return _RadialActionData(
        actionId: 'travel_door',
        label: AppLocale.t('map_travel_to', {
          'map': AppLocale.t(targetMap.nameKey),
        }),
        accent: SgTokens.spectralCyan,
        onTap: () => onTravel(door.id),
        child: const Icon(Icons.door_front_door_outlined),
      );
    }
    return _RadialActionData(
      actionId: 'enter_gate',
      label: AppLocale.t('enter_gate'),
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
      label: AppLocale.t('slash'),
      iconAssetId: HudLayoutSpec.assetIconSlash,
      accent: SgTokens.spectralCyan,
      cooldown: cooldown,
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

  List<_RadialActionData> _hubSecondaries() {
    final sim = controller.sim;
    return [
      _RadialActionData(
        actionId: 'hub_sword',
        label: AppLocale.t('sword'),
        iconAssetId: HudLayoutSpec.assetIconSword,
        accent: SgTokens.parchment,
        onTap: onOpenGates,
      ),
      _RadialActionData(
        actionId: 'hub_skills',
        label: AppLocale.t('skills'),
        iconAssetId: HudLayoutSpec.assetIconSkills,
        accent: SgTokens.arcaneViolet,
        onTap: () => onOpenCharacter(0),
      ),
      _RadialActionData(
        actionId: 'hub_quests',
        label: AppLocale.t('quests'),
        iconAssetId: HudLayoutSpec.assetIconQuestBook,
        accent: SgTokens.success,
        notification: sim.hasClaimableQuest,
        onTap: onOpenQuests,
      ),
      _RadialActionData(
        actionId: 'hub_forge',
        label: AppLocale.t('forge'),
        iconAssetId: HudLayoutSpec.assetIconForge,
        accent: const Color(0xFFFB923C),
        onTap: onOpenForge,
      ),
      _RadialActionData(
        actionId: 'hub_hero',
        label: AppLocale.t('hero'),
        iconAssetId: HudLayoutSpec.assetIconHero,
        accent: SgTokens.arcaneViolet,
        notification: sim.statPoints > 0,
        onTap: () => onOpenCharacter(0),
      ),
      _RadialActionData(
        actionId: 'hub_shadows',
        label: AppLocale.t('shadows'),
        iconAssetId: HudLayoutSpec.assetIconShadows,
        accent: const Color(0xFFC084FC),
        semanticValue: '${sim.shadows.length}',
        onTap: () => onOpenCharacter(2),
      ),
      _RadialActionData(
        actionId: 'hub_shop',
        label: AppLocale.t('shop'),
        iconAssetId: HudLayoutSpec.assetIconShop,
        accent: SgTokens.emberGold,
        onTap: onOpenShop,
      ),
    ];
  }

  List<_RadialActionData> _dungeonSecondaries(BuildContext context) {
    final sim = controller.sim;
    final metrics = layout.metrics;
    return [
      _RadialActionData(
        actionId: 'dash',
        label: AppLocale.t('dash'),
        iconAssetId: HudLayoutSpec.assetIconDash,
        accent: const Color(0xFF38BDF8),
        cooldown: sim.skillCooldowns[SkillId.dash] ?? 0.0,
        onTap: () {
          if (sim.hapticsEnabled) HapticFeedback.lightImpact();
          controller.send(
            const GameCommand(type: CommandType.skill, skill: SkillId.dash),
          );
        },
      ),
      _RadialActionData(
        actionId: 'storm',
        label: AppLocale.t('storm'),
        iconAssetId: HudLayoutSpec.assetIconStorm,
        accent: const Color(0xFFA855F7),
        cooldown: sim.skillCooldowns[SkillId.storm] ?? 0.0,
        onTap: () {
          if (sim.hapticsEnabled) HapticFeedback.mediumImpact();
          controller.send(
            const GameCommand(type: CommandType.skill, skill: SkillId.storm),
          );
        },
      ),
      _RadialActionData(
        actionId: 'domain',
        label: AppLocale.t('domain'),
        iconAssetId: HudLayoutSpec.assetIconDomain,
        accent: SgTokens.arcaneViolet,
        cooldown: sim.skillCooldowns[SkillId.monarchBurst] ?? 0.0,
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
        enabled: sim.canAriseNearby,
        notification: sim.canAriseNearby,
        semanticValue: sim.canAriseNearby ? 'available' : 'unavailable',
        onTap: sim.canAriseNearby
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
        onTap: () {
          sim.autoBattleEnabled = !sim.autoBattleEnabled;
          sim.saveVersion++;
          if (!sim.autoBattleEnabled) {
            controller.send(const GameCommand(type: CommandType.move));
          }
          controller.frameTick.value++;
        },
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
