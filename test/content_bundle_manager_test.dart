import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/content_bundle.dart';
import 'package:shadow_gates/engine/content_bundle_manager.dart';

String _fakeSha(Uint8List bytes) {
  final sum = bytes.fold<int>(0, (a, b) => (a + b) & 0xFF);
  return sum.toRadixString(16).padLeft(2, '0') * 32;
}

void main() {
  final bytesA = Uint8List.fromList([1, 2, 3, 4]);
  final bytesB = Uint8List.fromList([5, 6, 7, 8]);
  final shaA = _fakeSha(bytesA);
  final shaB = _fakeSha(bytesB);

  ContentBundle bundle({
    required String id,
    required int rev,
    int minBuild = 8,
    String channel = 'dev',
  }) => ContentBundle.parse(
    jsonEncode({
      'schemaVersion': 1,
      'bundleId': id,
      'revision': rev,
      'minBuildCode': minBuild,
      'channel': channel,
      'files': [
        {
          'path': 'content/maps/world.json',
          'sha256': shaA,
          'bytes': bytesA.length,
        },
        {
          'path': 'content/assets/manifest.json',
          'sha256': shaB,
          'bytes': bytesB.length,
        },
      ],
    }),
  );

  group('M2.2 ContentBundleManager atomic staging (R-21)', () {
    test(
      'a first launch pinned to defaults stays pinned on repeated calls',
      () async {
        final mgr = ContentBundleManager(
          appBuildCode: 8,
          computeSha256: _fakeSha,
          fetchFile: (path) async =>
              path.endsWith('manifest.json') ? bytesB : bytesA,
          persistSnapshot: (_) async {},
        );
        mgr.pinActiveSession();
        final result = await mgr.stageAndPromote(bundle(id: 'rev-1', rev: 1));
        expect(result.status, BundleStageStatus.stagedForNextSession);
        expect(mgr.committed?.bundle.revision, 1);
        expect(mgr.activeSession, isNull);
        mgr.pinActiveSession();
        expect(mgr.activeSession, isNull);
      },
    );

    test('a slow older download cannot overwrite a newer commit', () async {
      final pendingFile = Completer<Uint8List>();
      var first = true;
      final writes = <int>[];
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        computeSha256: _fakeSha,
        fetchFile: (path) async {
          if (first) {
            first = false;
            return pendingFile.future;
          }
          return path.endsWith('manifest.json') ? bytesB : bytesA;
        },
        persistSnapshot: (snapshot) async =>
            writes.add(snapshot.bundle.revision),
      );
      final older = mgr.stageAndPromote(bundle(id: 'rev-1', rev: 1));
      final newer = await mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
      expect(newer.status, BundleStageStatus.activated);
      pendingFile.complete(bytesA);
      expect((await older).status, BundleStageStatus.rejectedOlder);
      expect(writes, [2]);
      expect(mgr.activeSession?.bundle.revision, 2);
    });

    test(
      'queued saves wait for persistence and recover after a failed write',
      () async {
        final saving = Completer<void>();
        final release = Completer<void>();
        final writes = <int>[];
        final mgr = ContentBundleManager(
          appBuildCode: 8,
          computeSha256: _fakeSha,
          fetchFile: (path) async =>
              path.endsWith('manifest.json') ? bytesB : bytesA,
          persistSnapshot: (snapshot) async {
            writes.add(snapshot.bundle.revision);
            if (snapshot.bundle.revision == 1) {
              saving.complete();
              await release.future;
              throw StateError('storage interrupted');
            }
          },
        );
        final first = mgr.stageAndPromote(bundle(id: 'rev-1', rev: 1));
        await saving.future;
        final second = mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
        await Future<void>.delayed(Duration.zero);
        expect(writes, [1]);
        release.complete();
        expect((await first).status, BundleStageStatus.failedStorage);
        expect((await second).status, BundleStageStatus.activated);
        expect(writes, [1, 2]);
        expect(mgr.committed?.bundle.revision, 2);
      },
    );

    test('wrong-channel cache and update cannot enter a dev session', () async {
      final other = bundle(id: 'beta-1', rev: 1, channel: 'beta');
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        initialSnapshot: ContentSnapshot(bundle: other, files: const {}),
        computeSha256: _fakeSha,
        fetchFile: (_) async => fail('unexpected download'),
        persistSnapshot: (_) async => fail('unexpected save'),
      );
      expect(mgr.committed, isNull);
      expect(
        (await mgr.stageAndPromote(other)).status,
        BundleStageStatus.rejectedIncompatible,
      );
    });

    test('failed second asset leaves previous snapshot intact', () async {
      final initial = ContentSnapshot(
        bundle: bundle(id: 'rev-1', rev: 1),
        files: {'content/maps/world.json': bytesA},
      );
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        initialSnapshot: initial,
        computeSha256: _fakeSha,
        fetchFile: (path) async {
          if (path.endsWith('manifest.json')) throw Exception('network drop');
          return bytesA;
        },
        persistSnapshot: (_) async => fail('must not persist partial bundle'),
      );

      final res = await mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
      expect(res.status, BundleStageStatus.failedDownload);
      expect(mgr.committed?.bundle.bundleId, 'rev-1');
    });

    test('incorrect digest rejects bundle before persist', () async {
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        computeSha256: _fakeSha,
        fetchFile: (path) async => path.endsWith('manifest.json')
            ? Uint8List.fromList([9, 9, 9, 9])
            : bytesA,
        persistSnapshot: (_) async => fail('must not persist bad digest'),
      );

      final res = await mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
      expect(res.status, BundleStageStatus.failedDigest);
      expect(mgr.committed, isNull);
    });

    test('storage failure / interrupted activation keeps previous committed bundle', () async {
      final initial = ContentSnapshot(
        bundle: bundle(id: 'rev-1', rev: 1),
        files: {'content/maps/world.json': bytesA},
      );
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        initialSnapshot: initial,
        computeSha256: _fakeSha,
        fetchFile: (path) async =>
            path.endsWith('manifest.json') ? bytesB : bytesA,
        persistSnapshot: (_) async => throw Exception('disk full'),
      );

      final res = await mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
      expect(res.status, BundleStageStatus.failedStorage);
      expect(mgr.committed?.bundle.bundleId, 'rev-1');
      expect(mgr.activeSession?.bundle.bundleId, 'rev-1');
    });

    test('incompatible build is rejected without downloading', () async {
      final mgr = ContentBundleManager(
        appBuildCode: 8,
        computeSha256: _fakeSha,
        fetchFile: (_) async =>
            fail('must not download for incompatible build'),
        persistSnapshot: (_) async =>
            fail('must not persist incompatible build'),
      );

      final res = await mgr.stageAndPromote(
        bundle(id: 'rev-9', rev: 9, minBuild: 12),
      );
      expect(res.status, BundleStageStatus.rejectedIncompatible);
    });

    test(
      'late completion after session pin stages for next session only',
      () async {
        final initial = ContentSnapshot(
          bundle: bundle(id: 'rev-1', rev: 1),
          files: {'content/maps/world.json': bytesA},
        );
        ContentSnapshot? persisted;
        final mgr = ContentBundleManager(
          appBuildCode: 8,
          initialSnapshot: initial,
          computeSha256: _fakeSha,
          fetchFile: (path) async =>
              path.endsWith('manifest.json') ? bytesB : bytesA,
          persistSnapshot: (s) async => persisted = s,
        );

        mgr.pinActiveSession();
        final res = await mgr.stageAndPromote(bundle(id: 'rev-2', rev: 2));
        expect(res.status, BundleStageStatus.stagedForNextSession);
        expect(persisted?.bundle.bundleId, 'rev-2');
        expect(mgr.committed?.bundle.bundleId, 'rev-2');
        // Active session remains pinned to rev-1!
        expect(mgr.activeSession?.bundle.bundleId, 'rev-1');
      },
    );
  });
}
