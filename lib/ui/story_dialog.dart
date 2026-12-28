import 'package:flutter/material.dart';

import '../core/i18n/app_locale.dart';
import 'design_system.dart';

/// Full-screen dark-fantasy System transmission modal.
///
/// Automatically pauses the game simulation (via `sim.activeStoryTitle != null`)
/// until the player reads the full message and taps the OK button.
class StoryDialogCard extends StatelessWidget {
  const StoryDialogCard({
    super.key,
    required this.title,
    required this.body,
    required this.onDismiss,
  });

  final String title;
  final String body;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final isCompact = screen.height < 430;
    return Positioned.fill(
      child: Material(
        color: const Color(0xDD020617),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 20 : 32,
                vertical: isCompact ? 12 : 24,
              ),
              child: Container(
                key: const Key('system_story_dialog'),
                constraints: const BoxConstraints(maxWidth: 580),
                padding: EdgeInsets.symmetric(
                  horizontal: isCompact ? 20 : 28,
                  vertical: isCompact ? 16 : 24,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xF50F172A),
                      Color(0xF5090D1A),
                      Color(0xF5110A22),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: SgTokens.spectralCyan.withValues(alpha: 0.72),
                    width: 1.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: SgTokens.arcaneViolet.withValues(alpha: 0.32),
                      blurRadius: 32,
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: SgTokens.spectralCyan.withValues(alpha: 0.16),
                      blurRadius: 16,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header badge
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: SgTokens.spectralCyan.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: SgTokens.spectralCyan.withValues(alpha: 0.55),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.auto_awesome,
                                color: SgTokens.spectralCyan,
                                size: 14,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                AppLocale.t('system_msg'),
                                style: const TextStyle(
                                  color: SgTokens.spectralCyan,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: isCompact ? 10 : 14),
                    // Title
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SgTokens.parchment,
                        fontSize: isCompact ? 18 : 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                        height: 1.25,
                        shadows: [
                          Shadow(
                            color: SgTokens.arcaneViolet.withValues(alpha: 0.6),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: isCompact ? 8 : 12),
                    // Glowing divider
                    Container(
                      height: 1.2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            SgTokens.spectralCyan.withValues(alpha: 0.7),
                            SgTokens.arcaneViolet.withValues(alpha: 0.7),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: isCompact ? 10 : 16),
                    // Full untruncated message body
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SgTokens.parchment.withValues(alpha: 0.92),
                        fontSize: isCompact ? 13.5 : 15.5,
                        fontWeight: FontWeight.w500,
                        height: 1.55,
                        letterSpacing: 0.2,
                      ),
                    ),
                    SizedBox(height: isCompact ? 14 : 22),
                    // Prominent OK button (>=48dp touch target)
                    Center(
                      child: SizedBox(
                        width: 200,
                        height: 48,
                        child: ElevatedButton(
                          key: const Key('system_story_ok'),
                          onPressed: onDismiss,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SgTokens.spectralCyan,
                            foregroundColor: const Color(0xFF04101C),
                            elevation: 6,
                            shadowColor:
                                SgTokens.spectralCyan.withValues(alpha: 0.55),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            AppLocale.t('ok'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
