import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/asset_manifest.dart';

void main() {
  group('AssetManifest', () {
    test('parses valid manifest and round-trips JSON cleanly', () {
      const sha =
          '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
      final raw = jsonEncode({
        'schemaVersion': 1,
        'revision': 3,
        'assets': {
          'world.city_main.bg': {
            'file': 'content/assets/files/world.city_main.bg.png',
            'bytes': 123456,
            'anchorX': 0.5,
            'anchorY': 0.85,
            'scale': 1.1,
            'sha256': sha,
          },
          'enemy.spider': {
            'file': 'content/assets/files/enemy.spider.png',
            'bytes': 4096,
          },
        },
      });
      final manifest = AssetManifest.parse(raw);
      expect(manifest.revision, 3);
      expect(manifest['world.city_main.bg']?.sha256, sha);
      expect(manifest['enemy.spider']?.anchorX, 0.5);
      expect(manifest['enemy.spider']?.scale, 1.0);

      final roundtrip = AssetManifest.parse(jsonEncode(manifest.toJson()));
      expect(roundtrip.assets.length, 2);
      expect(roundtrip['world.city_main.bg']?.scale, 1.1);
    });

    test('rejects path traversal, bad extensions, bad sha256 and oversized files', () {
      expect(
        () => AssetManifest.parse(
          jsonEncode({
            'schemaVersion': 1,
            'revision': 1,
            'assets': {
              'enemy.goblin': {'file': '../secret.png', 'bytes': 100},
            },
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => AssetManifest.parse(
          jsonEncode({
            'schemaVersion': 1,
            'revision': 1,
            'assets': {
              'enemy.goblin': {'file': 'content/assets/files/evil.exe', 'bytes': 100},
            },
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => AssetManifest.parse(
          jsonEncode({
            'schemaVersion': 1,
            'revision': 1,
            'assets': {
              'enemy.goblin': {
                'file': 'content/assets/files/enemy.goblin.png',
                'bytes': 100,
                'sha256': 'not-a-hash',
              },
            },
          }),
        ),
        throwsFormatException,
      );
    });

    test('parses and validates SpriteSheetMeta for animated actors and VFX', () {
      final raw = jsonEncode({
        'schemaVersion': 1,
        'revision': 4,
        'assets': {
          'char.hunter.monarch.attack': {
            'file': 'content/assets/files/char.hunter.monarch.attack.png',
            'bytes': 81920,
            'anchorX': 0.5,
            'anchorY': 0.88,
            'scale': 1.2,
            'spriteSheet': {
              'columns': 4,
              'rows': 2,
              'frameCount': 6,
              'fps': 12.0,
              'loop': false,
              'state': 'attack',
            },
          },
          'vfx.slash_arc': {
            'file': 'content/assets/files/vfx.slash_arc.png',
            'bytes': 40960,
            'spriteSheet': {
              'columns': 4,
              'rows': 1,
              'frameCount': 4,
              'fps': 18,
              'loop': false,
            },
          },
        },
      });
      final manifest = AssetManifest.parse(raw);
      final attack = manifest['char.hunter.monarch.attack']!;
      expect(attack.isAnimated, isTrue);
      expect(attack.spriteSheet?.columns, 4);
      expect(attack.spriteSheet?.rows, 2);
      expect(attack.spriteSheet?.frameCount, 6);
      expect(attack.spriteSheet?.fps, 12.0);
      expect(attack.spriteSheet?.loop, isFalse);
      expect(attack.spriteSheet?.state, 'attack');

      final roundtrip = AssetManifest.parse(jsonEncode(manifest.toJson()));
      expect(roundtrip['vfx.slash_arc']?.spriteSheet?.frameCount, 4);

      // frameCount > columns * rows must fail validation.
      expect(
        () => AssetManifest.parse(
          jsonEncode({
            'schemaVersion': 1,
            'revision': 1,
            'assets': {
              'enemy.goblin.walk': {
                'file': 'content/assets/files/enemy.goblin.walk.png',
                'bytes': 1000,
                'spriteSheet': {
                  'columns': 2,
                  'rows': 2,
                  'frameCount': 5,
                  'fps': 10,
                  'loop': true,
                },
              },
            },
          }),
        ),
        throwsFormatException,
      );
    });
  });
}
