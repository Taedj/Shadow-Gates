import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shadow_gates/core/models/content_bundle.dart';
import 'package:shadow_gates/engine/content_bundle_manager.dart';
import 'package:shadow_gates/engine/content_snapshot_store.dart';

const worldPath = 'content/maps/world.json';
const imagePath = 'content/assets/files/scene.png';

String digest(Uint8List bytes) => sha256.convert(bytes).toString();

ContentSnapshot snapshot(int revision, {int minBuild = 12}) {
  final files = {
    worldPath: Uint8List.fromList(utf8.encode('{"revision":$revision}')),
    imagePath: Uint8List.fromList([1, 2, revision]),
  };
  return ContentSnapshot(
    bundle: ContentBundle.parse(
      jsonEncode({
        'schemaVersion': 1,
        'bundleId': 'scene-$revision',
        'revision': revision,
        'minBuildCode': minBuild,
        'channel': 'dev',
        'files': [
          for (final file in files.entries)
            {
              'path': file.key,
              'sha256': digest(file.value),
              'bytes': file.value.length,
            },
        ],
      }),
    ),
    files: files,
  );
}

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('shadow-gates-bundles-');
  });

  tearDown(() => directory.delete(recursive: true));

  Future<ContentSnapshotStore> open({int build = 12, String channel = 'dev'}) =>
      ContentSnapshotStore.open(
        directory,
        appBuildCode: build,
        channel: channel,
      );

  test(
    'offline reopen retains the complete map and media after a failed update',
    () async {
      final first = snapshot(1);
      final candidate = snapshot(2);
      final store = await open();
      await store.persist(first);
      final manager = ContentBundleManager(
        appBuildCode: 12,
        initialSnapshot: store.snapshot,
        fetchFile: (path) async {
          if (path == imagePath) throw const SocketException('Disconnected');
          return candidate.files[path]!;
        },
        computeSha256: digest,
        persistSnapshot: store.persist,
      )..pinActiveSession();
      final result = await manager.stageAndPromote(candidate.bundle);
      expect(result.status, BundleStageStatus.failedDownload);
      final reopened = await open();
      expect(reopened.snapshot!.bundle.revision, 1);
      expect(reopened.snapshot!.files, first.files);
    },
  );

  test(
    'pinned session stays on A, then reopens B or recovers A from disk',
    () async {
      final first = snapshot(1);
      final candidate = snapshot(2);
      final store = await open();
      await store.persist(first);
      final manager = ContentBundleManager(
        appBuildCode: 12,
        initialSnapshot: store.snapshot,
        fetchFile: (path) async => candidate.files[path]!,
        computeSha256: digest,
        persistSnapshot: store.persist,
      )..pinActiveSession();
      final result = await manager.stageAndPromote(candidate.bundle);
      expect(result.status, BundleStageStatus.stagedForNextSession);
      expect(manager.activeSession!.files, first.files);
      final reopened = await open();
      expect(reopened.snapshot!.files, candidate.files);
      await reopened.persist(candidate);
      final latest = File('${directory.path}/dev-1.bundle');
      final corrupt = await latest.readAsBytes();
      corrupt[corrupt.length - 1] ^= 1;
      await latest.writeAsBytes(corrupt, flush: true);
      expect((await open()).snapshot!.files, first.files);
      await latest.writeAsBytes([0, 0, 0, 100]);
      expect((await open()).snapshot!.files, first.files);
    },
  );

  test(
    'downgrade restores the previous compatible slot and preserves newer data',
    () async {
      final store = await open(build: 13);
      await store.persist(snapshot(1));
      await store.persist(snapshot(3, minBuild: 13));
      final downgraded = await open();
      expect(downgraded.snapshot!.bundle.revision, 1);
      await expectLater(downgraded.persist(snapshot(2)), throwsStateError);
      expect((await open(build: 13)).snapshot!.bundle.revision, 3);
      expect((await open(channel: 'beta')).snapshot, isNull);
    },
  );

  test(
    'a snapshot owns immutable bytes and cannot persist an incomplete payload',
    () async {
      final first = snapshot(1);
      final bytes = Uint8List.fromList(first.files[worldPath]!);
      final incomplete = ContentSnapshot(
        bundle: first.bundle,
        files: {worldPath: bytes},
      );
      bytes[0] = 0;
      expect(incomplete.files[worldPath], first.files[worldPath]);
      expect(() => incomplete.files[worldPath]![0] = 0, throwsUnsupportedError);
      final store = await open();
      await expectLater(store.persist(incomplete), throwsFormatException);
      expect((await open()).snapshot, isNull);
    },
  );
}
