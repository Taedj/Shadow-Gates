import 'package:flutter/material.dart';

import '../../engine/world_art_assets.dart';
import '../design_system.dart';
import 'hud_layout_spec.dart';

enum HudAssetKind { icon, portrait, frame, shape }

/// Input handed to a visual asset builder. Geometry and animation stay outside
/// so future AI Visual Factory art can replace procedural placeholders without
/// touching layout, hitboxes, or gameplay bindings.
class HudAssetVisual {
  const HudAssetVisual({
    required this.id,
    required this.size,
    required this.accent,
    this.child,
  });

  final String id;
  final double size;
  final Color accent;
  final Widget? child;
}

typedef HudAssetBuilder = Widget Function(
  BuildContext context,
  HudAssetVisual visual,
);

class HudAssetDescriptor {
  const HudAssetDescriptor({
    required this.id,
    required this.kind,
    required this.defaultAccent,
    this.fallbackIcon,
    this.className,
  });

  final String id;
  final HudAssetKind kind;
  final Color defaultAccent;
  final IconData? fallbackIcon;
  final String? className;
}

/// Centralized HUD visual asset registry.
///
/// Every HUD visual resolves a stable [HudLayoutSpec] asset identifier through
/// this registry. Procedural fallbacks are used by default; a future asset
/// pipeline can call [registerOverride] to swap a visual while the resolved
/// [HudLayout] geometry and hitboxes remain identical.
class SgHudAssets {
  SgHudAssets._();

  static final Map<String, HudAssetDescriptor> _descriptors = {
    HudLayoutSpec.assetPortraitFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetPortraitFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.spectralCyan,
    ),
    HudLayoutSpec.assetStatusFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetStatusFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.hairline,
    ),
    HudLayoutSpec.assetShortcutLang: HudAssetDescriptor(
      id: HudLayoutSpec.assetShortcutLang,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.spectralCyan,
      fallbackIcon: Icons.translate,
    ),
    HudLayoutSpec.assetShortcutDebug: HudAssetDescriptor(
      id: HudLayoutSpec.assetShortcutDebug,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.emberGold,
      fallbackIcon: Icons.bug_report,
    ),
    HudLayoutSpec.assetShortcutPause: HudAssetDescriptor(
      id: HudLayoutSpec.assetShortcutPause,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.parchment,
      fallbackIcon: Icons.pause,
    ),
    HudLayoutSpec.assetMinimapFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetMinimapFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.spectralCyan,
    ),
    HudLayoutSpec.assetIconSettings: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconSettings,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.spectralCyan,
      fallbackIcon: Icons.settings_outlined,
    ),
    HudLayoutSpec.assetIconMenu: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconMenu,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.parchment,
      fallbackIcon: Icons.more_vert,
    ),
    HudLayoutSpec.assetCurrencySilver: HudAssetDescriptor(
      id: HudLayoutSpec.assetCurrencySilver,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.silver,
      fallbackIcon: Icons.toll_outlined,
    ),
    HudLayoutSpec.assetCurrencyGold: HudAssetDescriptor(
      id: HudLayoutSpec.assetCurrencyGold,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.emberGold,
      fallbackIcon: Icons.monetization_on_outlined,
    ),
    HudLayoutSpec.assetCurrencyCrystals: HudAssetDescriptor(
      id: HudLayoutSpec.assetCurrencyCrystals,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.manaCyan,
      fallbackIcon: Icons.diamond_outlined,
    ),
    HudLayoutSpec.assetCurrencyKeys: HudAssetDescriptor(
      id: HudLayoutSpec.assetCurrencyKeys,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.arcaneViolet,
      fallbackIcon: Icons.vpn_key_outlined,
    ),
    HudLayoutSpec.assetQuestIcon: HudAssetDescriptor(
      id: HudLayoutSpec.assetQuestIcon,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.emberGold,
      fallbackIcon: Icons.assignment_outlined,
    ),
    HudLayoutSpec.assetJoystickBase: HudAssetDescriptor(
      id: HudLayoutSpec.assetJoystickBase,
      kind: HudAssetKind.shape,
      defaultAccent: SgTokens.spectralCyan,
    ),
    HudLayoutSpec.assetJoystickKnob: HudAssetDescriptor(
      id: HudLayoutSpec.assetJoystickKnob,
      kind: HudAssetKind.shape,
      defaultAccent: SgTokens.parchment,
    ),
    HudLayoutSpec.assetPrimaryFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetPrimaryFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.spectralCyan,
    ),
    HudLayoutSpec.assetSecondaryFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetSecondaryFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.hairline,
    ),
    HudLayoutSpec.assetIconSword: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconSword,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.parchment,
      fallbackIcon: Icons.gavel,
    ),
    HudLayoutSpec.assetIconSkills: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconSkills,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.arcaneViolet,
      fallbackIcon: Icons.auto_fix_high,
    ),
    HudLayoutSpec.assetIconForge: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconForge,
      kind: HudAssetKind.icon,
      defaultAccent: Color(0xFFFB923C),
      fallbackIcon: Icons.hardware,
    ),
    HudLayoutSpec.assetIconShop: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconShop,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.emberGold,
      fallbackIcon: Icons.storefront_outlined,
    ),
    HudLayoutSpec.assetIconQuestBook: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconQuestBook,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.success,
      fallbackIcon: Icons.menu_book_outlined,
    ),
    HudLayoutSpec.assetIconHero: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconHero,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.arcaneViolet,
      fallbackIcon: Icons.person_outline,
    ),
    HudLayoutSpec.assetIconShadows: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconShadows,
      kind: HudAssetKind.icon,
      defaultAccent: Color(0xFFC084FC),
      fallbackIcon: Icons.auto_awesome,
    ),
    HudLayoutSpec.assetIconGate: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconGate,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.spectralCyan,
      fallbackIcon: Icons.blur_circular,
    ),
    HudLayoutSpec.assetIconSlash: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconSlash,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.spectralCyan,
      fallbackIcon: Icons.bolt,
    ),
    HudLayoutSpec.assetIconArise: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconArise,
      kind: HudAssetKind.icon,
      defaultAccent: Color(0xFFC084FC),
      fallbackIcon: Icons.keyboard_double_arrow_up,
    ),
    HudLayoutSpec.assetIconDash: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconDash,
      kind: HudAssetKind.icon,
      defaultAccent: Color(0xFF38BDF8),
      fallbackIcon: Icons.directions_run,
    ),
    HudLayoutSpec.assetIconStorm: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconStorm,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.arcaneViolet,
      fallbackIcon: Icons.thunderstorm_outlined,
    ),
    HudLayoutSpec.assetIconDomain: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconDomain,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.arcaneViolet,
      fallbackIcon: Icons.blur_on,
    ),
    HudLayoutSpec.assetIconAuto: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconAuto,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.success,
      fallbackIcon: Icons.autorenew,
    ),
    HudLayoutSpec.assetIconPotionHp: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconPotionHp,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.bloodRed,
      fallbackIcon: Icons.local_drink_outlined,
    ),
    HudLayoutSpec.assetIconPotionMp: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconPotionMp,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.manaCyan,
      fallbackIcon: Icons.water_drop_outlined,
    ),
    HudLayoutSpec.assetIconNotification: HudAssetDescriptor(
      id: HudLayoutSpec.assetIconNotification,
      kind: HudAssetKind.icon,
      defaultAccent: SgTokens.bloodRed,
      fallbackIcon: Icons.circle,
    ),
    HudLayoutSpec.assetNameplateFrame: HudAssetDescriptor(
      id: HudLayoutSpec.assetNameplateFrame,
      kind: HudAssetKind.frame,
      defaultAccent: SgTokens.hairline,
    ),
    for (final className in HudLayoutSpec.portraitClasses)
      HudLayoutSpec.portraitAssetFor(className): HudAssetDescriptor(
        id: HudLayoutSpec.portraitAssetFor(className),
        kind: HudAssetKind.portrait,
        defaultAccent: _portraitAccent(className),
        className: className,
      ),
  };

  static final Map<String, HudAssetBuilder> _overrides = {};

  static Map<String, HudAssetDescriptor> get descriptors =>
      Map.unmodifiable(_descriptors);

  static HudAssetDescriptor? descriptor(String assetId) => _descriptors[assetId];

  static const _builderSlots = {
    HudLayoutSpec.assetPrimaryFrame: 'hud.primary_frame',
    HudLayoutSpec.assetSecondaryFrame: 'hud.secondary_frame',
    HudLayoutSpec.assetMinimapFrame: 'hud.minimap_frame',
    HudLayoutSpec.assetCurrencySilver: 'icon.currency.silver',
    HudLayoutSpec.assetCurrencyGold: 'icon.currency.gold',
    HudLayoutSpec.assetCurrencyCrystals: 'icon.currency.crystal',
    HudLayoutSpec.assetCurrencyKeys: 'icon.currency.key',
  };

  static bool hasOverride(String assetId) =>
      _overrides.containsKey(assetId) ||
      WorldArtAssets.resolve(_builderSlots[assetId] ?? assetId) != null;

  static void registerOverride(String assetId, HudAssetBuilder builder) {
    assert(
      _descriptors.containsKey(assetId),
      'Unknown HUD visual asset identifier: $assetId',
    );
    _overrides[assetId] = builder;
  }

  static void removeOverride(String assetId) => _overrides.remove(assetId);

  static void clearOverrides() => _overrides.clear();

  /// Resolves [assetId] to an override when registered, otherwise to its
  /// procedural placeholder visual.
  static Widget resolve(
    BuildContext context,
    String assetId, {
    required double size,
    required Color accent,
    Widget? child,
  }) {
    final override = _overrides[assetId];
    final visual = HudAssetVisual(
      id: assetId,
      size: size,
      accent: accent,
      child: child,
    );
    if (override != null) return override(context, visual);

    final image = WorldArtAssets.resolve(_builderSlots[assetId] ?? assetId);
    if (image != null) {
      final art = IgnorePointer(
        child: RawImage(image: image, width: size, height: size, fit: BoxFit.contain),
      );
      if (child == null || _descriptors[assetId]?.kind != HudAssetKind.frame) {
        return art;
      }
      return Stack(fit: StackFit.expand, children: [child, art]);
    }

    final descriptor = _descriptors[assetId];
    if (descriptor == null) {
      return child ?? SizedBox.square(dimension: size);
    }
    switch (descriptor.kind) {
      case HudAssetKind.icon:
        return Icon(descriptor.fallbackIcon, size: size, color: accent);
      case HudAssetKind.portrait:
        return _ProceduralPortrait(
          className: descriptor.className ?? 'novice',
          size: size,
          accent: accent,
        );
      case HudAssetKind.frame:
        return child ?? SizedBox.shrink();
      case HudAssetKind.shape:
        return child ?? SizedBox.square(dimension: size);
    }
  }

  static Color _portraitAccent(String className) => switch (className) {
        'assassin' => const Color(0xFF38BDF8),
        'battlemage' => const Color(0xFFA855F7),
        'monarch' => SgTokens.emberGold,
        _ => SgTokens.spectralCyan,
      };
}

class _ProceduralPortrait extends StatelessWidget {
  const _ProceduralPortrait({
    required this.className,
    required this.size,
    required this.accent,
  });

  final String className;
  final double size;
  final Color accent;

  IconData get _emblem => switch (className) {
        'assassin' => Icons.nights_stay_outlined,
        'battlemage' => Icons.auto_awesome,
        'monarch' => Icons.workspace_premium_outlined,
        _ => Icons.person_outline,
      };

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              accent.withValues(alpha: 0.42),
              SgTokens.abyss,
            ],
          ),
        ),
        child: Center(
          child: Icon(
            _emblem,
            size: size * 0.48,
            color: accent,
          ),
        ),
      ),
    );
  }
}
