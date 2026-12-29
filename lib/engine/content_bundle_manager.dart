import 'dart:async';
import 'dart:typed_data';

import '../core/models/content_bundle.dart';

enum BundleStageStatus {
  activated,
  stagedForNextSession,
  rejectedIncompatible,
  rejectedOlder,
  failedDownload,
  failedDigest,
  failedStorage,
}

class ContentSnapshot {
  ContentSnapshot({required this.bundle, required Map<String, Uint8List> files})
    : files = Map.unmodifiable({
        for (final file in files.entries)
          file.key: Uint8List.fromList(file.value).asUnmodifiableView(),
      });

  final ContentBundle bundle;
  final Map<String, Uint8List> files;
}

class BundleStageResult {
  const BundleStageResult({required this.status, this.error});

  final BundleStageStatus status;
  final String? error;
}

/// Pure-Dart atomic bundle staging & session-pinning manager (`M2.2`, `R-21`).
///
/// Downloads and verifies every file in a [ContentBundle] (byte size + SHA-256)
/// before switching the committed pointer. Once a session is pinned via
/// [pinActiveSession], late completions only stage for the next session so the
/// running game never sees half-updated content.
class ContentBundleManager {
  ContentBundleManager({
    required this.appBuildCode,
    required this.fetchFile,
    required this.computeSha256,
    required this.persistSnapshot,
    this.channel = 'dev',
    ContentSnapshot? initialSnapshot,
  }) : _committed =
           initialSnapshot?.bundle.channel == channel &&
               initialSnapshot!.bundle.isCompatibleWithBuild(appBuildCode)
           ? initialSnapshot
           : null;

  final int appBuildCode;
  final String channel;
  final Future<Uint8List> Function(String path) fetchFile;
  final FutureOr<String> Function(Uint8List bytes) computeSha256;
  final Future<void> Function(ContentSnapshot snapshot) persistSnapshot;

  ContentSnapshot? _committed;
  ContentSnapshot? _sessionSnapshot;
  bool _sessionPinned = false;
  Future<void> _commitTail = Future<void>.value();

  /// Latest verified bundle persisted for next (or current unpinned) session.
  ContentSnapshot? get committed => _committed;

  /// Snapshot pinned for the active gameplay session.
  ContentSnapshot? get activeSession =>
      _sessionPinned ? _sessionSnapshot : _committed;

  bool get isSessionPinned => _sessionPinned;

  /// Pins the current verified snapshot so late updates wait for next launch.
  void pinActiveSession() {
    if (_sessionPinned) return;
    _sessionSnapshot = _committed;
    _sessionPinned = true;
  }

  Future<BundleStageResult> stageAndPromote(ContentBundle candidate) async {
    if (candidate.channel != channel) {
      return BundleStageResult(
        status: BundleStageStatus.rejectedIncompatible,
        error: 'Expected channel $channel, received ${candidate.channel}.',
      );
    }
    if (!candidate.isCompatibleWithBuild(appBuildCode)) {
      return BundleStageResult(
        status: BundleStageStatus.rejectedIncompatible,
        error:
            'Requires build ${candidate.minBuildCode}, running $appBuildCode.',
      );
    }
    if (!candidate.canPromoteOver(
      _committed?.bundle,
      verified: true,
      appBuildCode: appBuildCode,
      expectedChannel: channel,
    )) {
      return BundleStageResult(
        status: BundleStageStatus.rejectedOlder,
        error: 'Bundle ${candidate.bundleId} is older than active revision.',
      );
    }

    final stagedFiles = <String, Uint8List>{};
    for (final file in candidate.files) {
      final Uint8List bytes;
      try {
        final downloaded = await fetchFile(file.path);
        if (downloaded.length != file.bytes) {
          return BundleStageResult(
            status: BundleStageStatus.failedDigest,
            error:
                'Size mismatch for ${file.path}: got ${downloaded.length}, expected ${file.bytes}.',
          );
        }
        bytes = Uint8List.fromList(downloaded);
      } catch (e) {
        return BundleStageResult(
          status: BundleStageStatus.failedDownload,
          error: 'Download failed for ${file.path}: $e',
        );
      }
      final String actualSha;
      try {
        actualSha = (await computeSha256(bytes.asUnmodifiableView()))
            .toLowerCase();
      } catch (e) {
        return BundleStageResult(
          status: BundleStageStatus.failedDigest,
          error: 'Digest verification failed for ${file.path}: $e',
        );
      }
      if (actualSha != file.sha256) {
        return BundleStageResult(
          status: BundleStageStatus.failedDigest,
          error: 'Digest mismatch for ${file.path}.',
        );
      }
      stagedFiles[file.path] = bytes;
    }

    final nextSnapshot = ContentSnapshot(
      bundle: candidate,
      files: stagedFiles,
    );
    final result = _commitTail.then((_) => _commit(nextSnapshot));
    _commitTail = result.then<void>((_) {});
    return result;
  }

  Future<BundleStageResult> _commit(ContentSnapshot nextSnapshot) async {
    if (!nextSnapshot.bundle.canPromoteOver(
      _committed?.bundle,
      verified: true,
      appBuildCode: appBuildCode,
      expectedChannel: channel,
    )) {
      return const BundleStageResult(
        status: BundleStageStatus.rejectedOlder,
        error: 'A different revision was committed during staging.',
      );
    }
    try {
      await persistSnapshot(nextSnapshot);
    } catch (e) {
      // Storage failure or interrupted activation leaves committed & active intact.
      return BundleStageResult(
        status: BundleStageStatus.failedStorage,
        error: 'Persist failed: $e',
      );
    }

    _committed = nextSnapshot;
    if (_sessionPinned) {
      return const BundleStageResult(
        status: BundleStageStatus.stagedForNextSession,
      );
    }
    return const BundleStageResult(status: BundleStageStatus.activated);
  }
}
