import 'package:flutter/services.dart';

/// Lightweight cross-platform SFX & tactile cue service.
/// Uses the native Android `shadow_gates/sfx` SoundPool channel for the 6
/// bundled `assets/sfx/*.wav` clips with zero external package dependencies.
class SfxService {
  static const MethodChannel _channel = MethodChannel('shadow_gates/sfx');
  static bool enabled = true;

  static void play(String clip) {
    if (!enabled) return;
    _channel.invokeMethod<void>('play', {'clip': clip}).catchError((_) {});
  }

  /// Registers a remote `.wav` override downloaded from the Game Builder.
  static Future<void> loadOverride(String clip, Uint8List bytes) async {
    await _channel.invokeMethod<void>('loadOverride', {
      'clip': clip,
      'bytes': bytes,
    });
  }

  /// Debug snapshots can probe a full set or activate it at cold startup.
  static Future<void> loadBundle(
    Map<String, Uint8List> clips, {
    required bool activate,
  }) async {
    try {
      await _channel.invokeMethod<void>('loadBundle', {
        'clips': clips,
        'activate': activate,
      });
    } on MissingPluginException {
      // An image-only snapshot is compatible with hosts without bundle audio.
      if (clips.isNotEmpty) rethrow;
    }
  }

  static void slash() => play('slash');
  static void crit() => play('crit');
  static void dash() => play('dash');
  static void domain() => play('domain');
  static void arise() => play('arise');
  static void levelUp() => play('level_up');

  static void tap() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.click);
  }

  static void alert() {
    if (!enabled) return;
    SystemSound.play(SystemSoundType.alert);
  }
}
