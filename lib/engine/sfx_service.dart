import 'package:flutter/services.dart';

/// Lightweight cross-platform SFX & tactile cue service.
/// Zero external package dependency; ready to swap in asset audio later.
class SfxService {
  static bool enabled = true;

  static void tap() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.click);
  }

  static void alert() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.alert);
  }
}
