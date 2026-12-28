import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/content_bundle.dart';

void main() {
  final validDigestA = 'a' * 64;
  final validDigestB = 'b' * 64;

  ContentBundle makeBundle({
    required String id,
    required int rev,
    int minBuild = 8,
    String channel = 'dev',
    String? worldDigest,
  }) {
    return ContentBundle.parse(
      jsonEncode({
        'schemaVersion': 1,
        'bundleId': id,
        'revision': rev,
        'minBuildCode': minBuild,
        'channel': channel,
        'files': [
          {
            'path': 'content/maps/world.json',
            'sha256': worldDigest ?? validDigestA,
            'bytes': 1234,
          },
          {
            'path': 'content/assets/manifest.json',
            'sha256': validDigestB,
            'bytes': 512,
          },
        ],
      }),
    );
  }

  group('M2.1 ContentBundle', () {
    test('parses valid bundle and round-trips JSON cleanly', () {
      final b = makeBundle(id: 'dev-rev-14', rev: 14, minBuild: 8);
      expect(b.bundleId, 'dev-rev-14');
      expect(b.revision, 14);
      expect(b.files.length, 2);
      final reparsed = ContentBundle.parse(jsonEncode(b.toJson()));
      expect(reparsed.bundleId, b.bundleId);
      expect(reparsed.files.first.sha256, validDigestA);
    });

    test('rejects path traversal, duplicate paths, and invalid SHA-256', () {
      expect(
        () => ContentBundle.parse(
          jsonEncode({
            'schemaVersion': 1,
            'bundleId': 'bad-path',
            'revision': 1,
            'minBuildCode': 1,
            'files': [
              {
                'path': 'content/../secret.json',
                'sha256': validDigestA,
                'bytes': 10,
              },
            ],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => ContentBundle.parse(
          jsonEncode({
            'schemaVersion': 1,
            'bundleId': 'bad-sha',
            'revision': 1,
            'minBuildCode': 1,
            'files': [
              {
                'path': 'content/maps/world.json',
                'sha256': 'not-a-sha',
                'bytes': 10,
              },
            ],
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => ContentBundle.parse(
          jsonEncode({
            'schemaVersion': 1,
            'bundleId': 'dup-path',
            'revision': 1,
            'minBuildCode': 1,
            'files': [
              {
                'path': 'content/maps/world.json',
                'sha256': validDigestA,
                'bytes': 10,
              },
              {
                'path': 'content/maps/world.json',
                'sha256': validDigestB,
                'bytes': 12,
              },
            ],
          }),
        ),
        throwsFormatException,
      );
    });

    test('failed, older, or incompatible jobs cannot replace a newer accepted bundle', () {
      final current = makeBundle(id: 'dev-rev-14', rev: 14, minBuild: 8);
      final older = makeBundle(id: 'dev-rev-13', rev: 13, minBuild: 8);
      final newer = makeBundle(id: 'dev-rev-15', rev: 15, minBuild: 8);
      final futureBuild = makeBundle(id: 'dev-rev-16', rev: 16, minBuild: 12);
      final sameRevDiffId = makeBundle(
        id: 'dev-rev-14-alt',
        rev: 14,
        minBuild: 8,
      );

      expect(
        older.canPromoteOver(current, verified: true, appBuildCode: 8),
        isFalse,
      );
      expect(
        sameRevDiffId.canPromoteOver(current, verified: true, appBuildCode: 8),
        isFalse,
      );
      expect(
        newer.canPromoteOver(current, verified: false, appBuildCode: 8),
        isFalse,
      );
      expect(
        futureBuild.canPromoteOver(current, verified: true, appBuildCode: 8),
        isFalse,
      );
      expect(
        newer.canPromoteOver(current, verified: true, appBuildCode: 8),
        isTrue,
      );
      expect(
        current.canPromoteOver(current, verified: true, appBuildCode: 8),
        isTrue,
      );
    });

    test('promotion keeps channels separate even on first install', () {
      final dev = makeBundle(id: 'dev-rev-14', rev: 14);
      final beta = makeBundle(id: 'beta-rev-15', rev: 15, channel: 'beta');

      expect(
        beta.canPromoteOver(null, verified: true, appBuildCode: 8),
        isFalse,
      );
      expect(
        beta.canPromoteOver(
          dev,
          verified: true,
          appBuildCode: 8,
          expectedChannel: 'beta',
        ),
        isFalse,
      );
      expect(
        beta.canPromoteOver(
          null,
          verified: true,
          appBuildCode: 8,
          expectedChannel: 'beta',
        ),
        isTrue,
      );
    });

    test(
      'bundle IDs are immutable and rollback advances the channel revision',
      () {
        final current = makeBundle(id: 'dev-rev-14', rev: 14);
        final currentJson = current.toJson();
        final reordered = ContentBundle.parse(
          jsonEncode({
            ...currentJson,
            'files': (currentJson['files'] as List).reversed.toList(),
          }),
        );
        final changedAtSameRevision = makeBundle(
          id: current.bundleId,
          rev: current.revision,
          worldDigest: validDigestB,
        );
        final changedAtNewRevision = makeBundle(
          id: current.bundleId,
          rev: current.revision + 1,
          minBuild: 7,
        );
        final rollback = makeBundle(id: 'dev-rev-13', rev: 15);

        expect(
          reordered.canPromoteOver(current, verified: true, appBuildCode: 8),
          isTrue,
        );
        expect(
          changedAtSameRevision.canPromoteOver(
            current,
            verified: true,
            appBuildCode: 8,
          ),
          isFalse,
        );
        expect(
          changedAtNewRevision.canPromoteOver(
            current,
            verified: true,
            appBuildCode: 8,
          ),
          isFalse,
        );
        expect(
          rollback.canPromoteOver(current, verified: true, appBuildCode: 8),
          isTrue,
        );
      },
    );

    test('rejects noncanonical paths and files acting as directories', () {
      final header = makeBundle(id: 'paths-rev-1', rev: 1).toJson();
      for (final paths in [
        ['content//world.json'],
        ['content/maps/./world.json'],
        ['content/maps/world.json/extra.png', 'content/maps/world.json'],
      ]) {
        expect(
          () => ContentBundle.parse(
            jsonEncode({
              ...header,
              'files': [
                for (final path in paths)
                  {'path': path, 'sha256': validDigestA, 'bytes': 1},
              ],
            }),
          ),
          throwsFormatException,
          reason: paths.toString(),
        );
      }
    });

    test(
      'caps the descriptor in UTF-8 bytes and the total declared payload',
      () {
        final header = makeBundle(id: 'size-rev-1', rev: 1).toJson();
        final raw = jsonEncode({
          ...header,
          'note': 'ع' * (ContentBundle.maxBytes ~/ 2),
        });
        expect(raw.length, lessThan(ContentBundle.maxBytes));
        expect(() => ContentBundle.parse(raw), throwsFormatException);

        final fullSize =
            ContentBundle.maxPayloadBytes ~/ ContentFileDigest.maxBytes;
        ContentBundle parseWithFiles(int fileCount) => ContentBundle.parse(
          jsonEncode({
            ...header,
            'files': [
              for (var index = 0; index < fileCount; index++)
                {
                  'path': 'content/assets/image_$index.png',
                  'sha256': validDigestA,
                  'bytes': ContentFileDigest.maxBytes,
                },
            ],
          }),
        );
        expect(parseWithFiles(fullSize).files, hasLength(fullSize));
        expect(() => parseWithFiles(fullSize + 1), throwsFormatException);
      },
    );
  });
}
