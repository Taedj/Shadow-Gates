import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../../core/models/engine_config.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';

class _QuickMenuEntry {
  const _QuickMenuEntry({
    required this.id,
    required this.label,
    required this.accent,
    required this.onTap,
    this.iconAssetId,
    this.icon,
    this.notification = false,
  });

  final String id;
  final String label;
  final String? iconAssetId;
  final IconData? icon;
  final Color accent;
  final VoidCallback onTap;
  final bool notification;
}

/// Compact quick menu opened from the three-dot button. Displays per-row
/// notification dots so players never miss stat points, quests, or daily gifts
/// after hiding city radial circles.
class HudQuickMenu extends StatelessWidget {
  const HudQuickMenu({
    super.key,
    required this.layout,
    required this.onClose,
    required this.onOpenGates,
    required this.onOpenCharacter,
    required this.onOpenForge,
    required this.onOpenQuests,
    required this.onOpenShop,
    this.onReturnCity,
    this.characterNotice = false,
    this.questsNotice = false,
    this.shopNotice = false,
  });

  final HudLayout layout;
  final VoidCallback onClose;
  final VoidCallback? onOpenGates;
  final VoidCallback onOpenCharacter;
  final VoidCallback onOpenForge;
  final VoidCallback onOpenQuests;
  final VoidCallback onOpenShop;
  final VoidCallback? onReturnCity;
  final bool characterNotice;
  final bool questsNotice;
  final bool shopNotice;

  @override
  Widget build(BuildContext context) {
    final baseRect = layout.menuPopupRect;
    final rows = <_QuickMenuEntry>[
      if (onOpenGates != null)
        _QuickMenuEntry(
          id: 'gates',
          label: AppLocale.t(EngineConfig.active?.hasGateJournal == true
              ? 'gate_journal' : 'tt_gates'),
          iconAssetId: HudLayoutSpec.assetIconGate,
          accent: SgTokens.spectralCyan,
          onTap: onOpenGates!,
        ),
      _QuickMenuEntry(
        id: 'character',
        label: AppLocale.t('tt_char'),
        iconAssetId: HudLayoutSpec.assetIconHero,
        accent: SgTokens.arcaneViolet,
        notification: characterNotice,
        onTap: onOpenCharacter,
      ),
      _QuickMenuEntry(
        id: 'forge',
        label: AppLocale.t('forge'),
        iconAssetId: HudLayoutSpec.assetIconForge,
        accent: const Color(0xFFFB923C),
        onTap: onOpenForge,
      ),
      _QuickMenuEntry(
        id: 'quests',
        label: AppLocale.t('quests'),
        iconAssetId: HudLayoutSpec.assetIconQuestBook,
        accent: SgTokens.success,
        notification: questsNotice,
        onTap: onOpenQuests,
      ),
      _QuickMenuEntry(
        id: 'shop',
        label: AppLocale.t('shop'),
        iconAssetId: HudLayoutSpec.assetIconShop,
        accent: SgTokens.emberGold,
        notification: shopNotice,
        onTap: onOpenShop,
      ),
      if (onReturnCity != null)
        _QuickMenuEntry(
          id: 'return_city',
          label: AppLocale.t('return_city'),
          icon: Icons.home_outlined,
          accent: SgTokens.spectralCyan,
          onTap: onReturnCity!,
        ),
    ];

    final order = switch (EngineConfig.active?.menuOrder) {
      MenuOrder.progression => ['character', 'quests', 'gates', 'forge', 'shop', 'return_city'],
      MenuOrder.trade => ['forge', 'shop', 'character', 'quests', 'gates', 'return_city'],
      _ => null,
    };
    if (order != null) {
      rows.sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
    }
    final background = switch (EngineConfig.active?.hudTheme) {
      HudTheme.frost => const Color(0xF008273C),
      HudTheme.ember => const Color(0xF0331B19),
      _ => const Color(0xF00B1222),
    };
    final maxHeight = math.max(120.0, layout.size.height - baseRect.top - 10.0);
    final rowHeight =
        ((baseRect.height - 10.0) / 5).clamp(32.0, 44.0).toDouble();
    final targetHeight =
        math.min(maxHeight, rowHeight * rows.length + 10.0).toDouble();
    final rect = Rect.fromLTWH(
      baseRect.left,
      baseRect.top,
      baseRect.width,
      targetHeight,
    );
    final fontSize = math.max(9.6, layout.metrics.sp(10.6));

    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            key: const Key('hud_menu_barrier'),
            behavior: HitTestBehavior.opaque,
            onTap: onClose,
            child: const SizedBox.expand(),
          ),
        ),
        Positioned.fromRect(
          rect: rect,
          child: Container(
            key: const Key('hud_quick_menu'),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: SgTokens.emberGold.withValues(alpha: 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.55),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                for (final row in rows)
                  Expanded(
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        key: Key('hud_menu_item_${row.id}'),
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          onClose();
                          row.onTap();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: [
                              if (row.icon != null)
                                Icon(
                                  row.icon,
                                  size: math.max(15.0, rowHeight * 0.48),
                                  color: row.accent,
                                )
                              else
                                SgHudAssets.resolve(
                                  context,
                                  row.iconAssetId!,
                                  size: math.max(15.0, rowHeight * 0.48),
                                  accent: row.accent,
                                ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  row.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: SgTokens.parchment,
                                    fontSize: fontSize,
                                    fontWeight: FontWeight.w800,
                                    height: 1.05,
                                  ),
                                ),
                              ),
                              if (row.notification)
                                Container(
                                  key: Key('hud_menu_dot_${row.id}'),
                                  width: 8,
                                  height: 8,
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: SgTokens.bloodRed,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Color(0x99EF4444),
                                        blurRadius: 4,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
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
