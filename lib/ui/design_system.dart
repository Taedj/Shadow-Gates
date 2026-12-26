import 'package:flutter/material.dart';

/// Centralized design tokens for Shadow Gates mobile UI.
class SgTokens {
  SgTokens._();

  // Colors
  static const bg = Color(0xFF030712);
  static const panel = Color(0xDD0B1222);
  static const border = Color(0xFF38BDF8);
  static const violet = Color(0xFFA855F7);
  static const gold = Color(0xFFFACC15);
  static const danger = Color(0xFFEF4444);
  static const success = Color(0xFF22C55E);
  static const text = Colors.white;
  static const textMuted = Color(0xB3FFFFFF);

  // Dark fantasy HUD palette (mobile master HUD specification)
  static const obsidian = Color(0xFF05070D);
  static const abyss = Color(0xFF0B1020);
  static const midnight = Color(0xF20D1424);
  static const panelRaised = Color(0xF0162036);
  static const slate = Color(0xFF1B2940);
  static const hairline = Color(0xFF2A3A56);
  static const spectralCyan = border;
  static const arcaneViolet = violet;
  static const emberGold = gold;
  static const bloodRed = danger;
  static const manaCyan = Color(0xFF22D3EE);
  static const healthRed = Color(0xFFEF4444);
  static const hpBack = Color(0xFF3A151B);
  static const mpBack = Color(0xFF0D2A3A);
  static const silver = Color(0xFFCBD5E1);
  static const parchment = Color(0xFFF3EAD8);
  static const muted = Color(0x99FFFFFF);
  static const disabled = Color(0xFF64748B);
  static const indigoDeep = Color(0xFF4527A0);

  // Spacing scale
  static const double s4 = 4;
  static const double s6 = 6;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s12 = 12;
  static const double s14 = 14;
  static const double s16 = 16;
  static const double s20 = 20;

  // Radii
  static const double r8 = 8;
  static const double r12 = 12;
  static const double r16 = 16;

  // Touch targets
  static const double minTouch = 44;
  static const double minTouchHud = 48;

  // Durations
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);

  // Typography
  static const TextStyle title = TextStyle(
    color: text,
    fontSize: 20,
    fontWeight: FontWeight.w900,
    letterSpacing: 0.4,
  );
  static const TextStyle body = TextStyle(
    color: text,
    fontSize: 12.5,
    fontWeight: FontWeight.w500,
    height: 1.35,
  );
  static const TextStyle caption = TextStyle(
    color: textMuted,
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
  );
}

class SgButton extends StatelessWidget {
  const SgButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = true,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final bg = danger
        ? SgTokens.danger
        : (primary ? SgTokens.border : Colors.transparent);
    final fg = primary || danger ? Colors.black : Colors.white;
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: icon != null ? Icon(icon, size: 16) : const SizedBox.shrink(),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 11.5)),
      style: ElevatedButton.styleFrom(
        backgroundColor: bg,
        foregroundColor: fg,
        minimumSize: const Size(0, SgTokens.minTouch),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SgTokens.r12)),
      ),
    );
  }
}

class SgPanel extends StatelessWidget {
  const SgPanel({super.key, required this.child, this.accent = SgTokens.border});

  final Widget child;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(SgTokens.s12),
      decoration: BoxDecoration(
        color: SgTokens.panel,
        borderRadius: BorderRadius.circular(SgTokens.r12),
        border: Border.all(color: accent.withValues(alpha: 0.7)),
      ),
      child: child,
    );
  }
}
