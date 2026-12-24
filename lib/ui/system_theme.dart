import 'package:flutter/material.dart';

class SystemTheme {
  static const Color bg = Color(0xFF030712);
  static const Color panel = Color(0xDD0B1222);
  static const Color border = Color(0xFF38BDF8);
  static const Color violet = Color(0xFFA855F7);
  static const Color gold = Color(0xFFFACC15);
  static const Color danger = Color(0xFFEF4444);
  static const Color success = Color(0xFF22C55E);

  static BoxDecoration systemBox({Color accent = border, double radius = 12}) {
    return BoxDecoration(
      color: panel,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: accent.withValues(alpha: 0.72), width: 1.4),
      boxShadow: [
        BoxShadow(
          color: accent.withValues(alpha: 0.18),
          blurRadius: 16,
          spreadRadius: 1,
        ),
      ],
    );
  }
}
