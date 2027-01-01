import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/vfx_effect_tree.dart';
import 'package:shadow_gates/engine/vfx_tree_executor.dart';

void main() {
  test('VfxEnvelope evaluates attack, sustain, decay and loop cleanly', () {
    const env = VfxEnvelope(start: 0.1, duration: 1.0, attack: 0.2, sustain: 0.4, curve: VfxCurve.linear);
    expect(env.evaluate(0.05), 0.0);
    expect(env.evaluate(0.2), closeTo(0.5, 1e-6));
    expect(env.evaluate(0.5), closeTo(1.0, 1e-6));
    expect(env.evaluate(0.9), closeTo(0.5, 1e-6));
    expect(env.evaluate(1.2), 0.0);

    const loopEnv = VfxEnvelope(duration: 1.0, attack: 0.0, sustain: 1.0, loop: true);
    expect(loopEnv.evaluate(2.5), closeTo(1.0, 1e-6));
  });

  test('VfxEffectTree round-trips JSON and enforces Android budgets', () {
    final original = VfxEffectTree.builtInPresets['vfx.monarch_domain']!;
    final decoded = VfxEffectTree.fromJson(original.toJson());
    expect(decoded.effectId, 'vfx.monarch_domain');
    expect(decoded.elements.length, original.elements.length);
    expect(decoded.totalDuration, closeTo(0.90, 1e-6));

    // Reject too many elements.
    expect(
      () => VfxEffectTree.fromJson({
        'effectId': 'too_big',
        'elements': List.generate(
          VfxEffectTree.maxElements + 1,
          (i) => {'id': 'e$i', 'kind': 'particle'},
        ),
      }),
      throwsFormatException,
    );

    // Clamp particle count to hard mobile limit.
    final clamped = VfxElement.fromJson({'id': 'burst', 'kind': 'particle', 'count': 999});
    expect(clamped.count, VfxElement.maxParticlesPerElement);
  });

  test('VfxTreeExecutor paints built-in presets with normal and reducedMotion modes', () {
    const executor = VfxTreeExecutor();
    for (final preset in VfxEffectTree.builtInPresets.values) {
      for (final reduced in [false, true]) {
        final recorder = PictureRecorder();
        final canvas = Canvas(recorder);
        final instance = ActiveVfxInstance(
          tree: preset,
          worldOrigin: const Offset(4, 3),
          facingAngle: 0.5,
          elapsed: preset.totalDuration * 0.35,
        );
        executor.paint(
          canvas: canvas,
          viewportSize: const Size(844, 390),
          instance: instance,
          project: (p) => Offset(422 + p.dx * 30, 195 + p.dy * 20),
          pixelsPerUnit: 30,
          reducedMotion: reduced,
        );
        final picture = recorder.endRecording();
        picture.dispose();
        expect(instance.isFinished, false);
      }
    }
  });
}
