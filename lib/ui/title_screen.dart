import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import 'system_theme.dart';
import 'design_system.dart';
import 'apk_update_button.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key, required this.onAwaken, this.offlineCampaign = false});
  final VoidCallback? onAwaken;
  final bool offlineCampaign;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SgTokens.bg,
      body: Stack(
        children: [
          // Animated 2.5D Gate Portal background
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _anim,
              builder: (_, _) => CustomPaint(
                painter: _GatePortalPainter(_anim.value * pi * 2),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: SystemTheme.systemBox(radius: 16),
                        child: Text(
                          AppLocale.t('alpha_badge'),
                          style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (kDebugMode && !kIsWeb && !widget.offlineCampaign &&
                              defaultTargetPlatform == TargetPlatform.android)
                            const ApkUpdateButton(),
                          OutlinedButton.icon(
                            onPressed: AppLocale.toggle,
                            icon: const Icon(Icons.language, size: 15, color: SystemTheme.border),
                            label: Text(
                              AppLocale.isAr ? 'EN' : 'عربي',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: SystemTheme.border.withValues(alpha: 0.6)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              minimumSize: const Size(0, 30),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: SystemTheme.systemBox(accent: SystemTheme.violet, radius: 16),
                            child: Text(
                              AppLocale.t(widget.offlineCampaign ? 'campaign_badge' : 'server_badge'),
                              style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const Spacer(),
                  Builder(builder: (context) {
                    final h = MediaQuery.sizeOf(context).height;
                    final titleSize = (h * 0.105).clamp(28.0, 44.0).toDouble();
                    return Text(
                      AppLocale.t('app_title'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        shadows: const [
                          Shadow(color: SystemTheme.border, blurRadius: 24),
                          Shadow(color: SystemTheme.violet, blurRadius: 40),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  Text(
                    AppLocale.t('app_subtitle'),
                    style: const TextStyle(
                      color: Color(0xFFBAE6FD),
                      fontSize: 15,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 36),
                  SizedBox(
                    width: 240,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: widget.onAwaken,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SystemTheme.border,
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                        elevation: 12,
                        shadowColor: SystemTheme.border.withValues(alpha: 0.65),
                      ),
                      child: Text(
                        AppLocale.t('tap_to_awaken'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, letterSpacing: 1.0),
                      ),
                    ),
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 12),
                    Text(
                      AppLocale.t(widget.onAwaken == null ? 'campaign_load_failed' : 'debug_tip'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: widget.onAwaken == null ? Colors.amber : Colors.white38, fontSize: 11),
                    ),
                  ],
                  const Spacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GatePortalPainter extends CustomPainter {
  const _GatePortalPainter(this.phase);
  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.48);
    final r = min(size.width, size.height) * 0.34;

    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          radius: 0.95,
          colors: [Color(0xFF1E1B4B), Color(0xFF0A0F1E), Color(0xFF020617)],
        ).createShader(Offset.zero & size),
    );

    // Glowing swirling rings
    for (var i = 0; i < 3; i++) {
      final pulse = 1.0 + sin(phase + i * 1.4) * 0.05;
      final rect = Rect.fromCenter(center: center, width: r * 2 * pulse, height: r * 1.45 * pulse);
      canvas.drawArc(
        rect,
        phase * (i.isEven ? 1 : -1) + i,
        pi * 1.35,
        false,
        Paint()
          ..color = (i == 1 ? SystemTheme.violet : SystemTheme.border).withValues(alpha: 0.42)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5 - i * 0.6,
      );
    }

    // Core portal glow
    canvas.drawOval(
      Rect.fromCenter(center: center, width: r * 1.4, height: r * 1.0),
      Paint()
        ..shader = RadialGradient(
          colors: [
            SystemTheme.border.withValues(alpha: 0.25),
            SystemTheme.violet.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCenter(center: center, width: r * 1.5, height: r * 1.1)),
    );

    // Rising embers
    for (var i = 0; i < 18; i++) {
      final t = ((phase / (pi * 2)) + i / 18.0) % 1.0;
      final x = center.dx + sin(i * 2.7 + phase) * r * 1.15;
      final y = size.height * (0.92 - t * 0.85);
      canvas.drawCircle(
        Offset(x, y),
        2.2 + (i % 3),
        Paint()
          ..color = (i.isEven ? SystemTheme.border : SystemTheme.violet)
              .withValues(alpha: (1 - t) * 0.65),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GatePortalPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
