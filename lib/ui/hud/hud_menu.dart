import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/i18n/app_locale.dart';
import '../design_system.dart';
import 'hud_assets.dart';
import 'hud_layout.dart';
import 'hud_layout_spec.dart';

class _QuickMenuEntry {
  const _QuickMenuEntry({
    required this.id,
    required this.label,
    required this.iconAssetId,
    required this.accent,
    required this.onTap,
  });

  final String id;
  final String label;
  final String iconAssetId;
  final Color accent;
  final VoidCallback onTap;
}

/// Lightweight compact quick menu opened from the three-dot button. Dismissed
/// by tapping outside or choosing an entry; every entry routes to a real panel.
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
  });

  final HudLayout layout;
  final VoidCallback onClose;
  final VoidCallback onOpenGates;
  final VoidCallback onOpenCharacter;
  final VoidCallback onOpenForge;
  final VoidCallback onOpenQuests;
  final VoidCallback onOpenShop;

  @override
  Widget build(BuildContext context) {
    final rect = layout.menuPopupRect;
    final rows = <_QuickMenuEntry>[
      _QuickMenuEntry(
        id: 'gates',
        label: AppLocale.t('tt_gates'),
        iconAssetId: HudLayoutSpec.assetIconGate,
        accent: SgTokens.spectralCyan,
        onTap: onOpenGates,
      ),
      _QuickMenuEntry(
        id: 'character',
        label: AppLocale.t('tt_char'),
        iconAssetId: HudLayoutSpec.assetIconHero,
        accent: SgTokens.arcaneViolet,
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
        onTap: onOpenQuests,
      ),
      _QuickMenuEntry(
        id: 'shop',
        label: AppLocale.t('shop'),
        iconAssetId: HudLayoutSpec.assetIconShop,
        accent: SgTokens.emberGold,
        onTap: onOpenShop,
      ),
    ];

    final rowHeight = math.max(
      30.0,
      (rect.height - 8.0) / rows.length,
    );
    final fontSize = math.max(8.6, layout.metrics.sp(10.0));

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
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: SgTokens.midnight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: SgTokens.emberGold.withValues(alpha: 0.5),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
            for (final row in rows)
              Expanded(
                child: InkWell(
                  key: Key('hud_menu_item_${row.id}'),
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    onClose();
                    row.onTap();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Row(
                      children: [
                        SgHudAssets.resolve(
                          context,
                          row.iconAssetId,
                          size: math.max(12.0, rowHeight * 0.52),
                          accent: row.accent,
                        ),
                        SizedBox(width: math.max(4.0, rowHeight * 0.18)),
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
                      ],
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
