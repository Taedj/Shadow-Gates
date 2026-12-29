import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../core/models/content_bundle.dart';
import 'content_bundle_manager.dart';

/// Stores two complete revisions in an app-private directory. One bundle
/// manager owns the store and serializes calls to [persist].
class ContentSnapshotStore {
  ContentSnapshotStore._(this._directory, this._appBuildCode, this._channel);

  final Directory _directory;
  final int _appBuildCode;
  final String _channel;
  int? _startupSlot;
  int _lastWriteSlot = 1;
  ContentSnapshot? _snapshot;
  ContentBundle? _newestBundle;

  ContentSnapshot? get snapshot => _snapshot;

  /// A corrupt or incomplete slot can be ignored while opening the other slot.
  static Future<ContentSnapshotStore> open(
    Directory directory, {
    required int appBuildCode,
    String channel = 'dev',
    Future<bool> Function(ContentSnapshot)? accept,
  }) async {
    if (!ContentBundle.allowedChannels.contains(channel)) {
      throw ArgumentError.value(channel, 'channel');
    }
    final store = ContentSnapshotStore._(directory, appBuildCode, channel);
    final candidates = <({int slot, ContentSnapshot snapshot})>[];
    for (var slot = 0; slot < 2; slot++) {
      final candidate = await store._readSlot(slot);
      if (candidate != null) candidates.add((slot: slot, snapshot: candidate));
    }
    candidates.sort(
      (a, b) =>
          b.snapshot.bundle.revision.compareTo(a.snapshot.bundle.revision),
    );
    for (final candidate in candidates) {
      final bundle = candidate.snapshot.bundle;
      if (!bundle.isCompatibleWithBuild(appBuildCode)) {
        store._newestBundle ??= bundle;
        continue;
      }
      if (accept != null && !await accept(candidate.snapshot)) continue;
      store._newestBundle ??= bundle;
      store._startupSlot = candidate.slot;
      store._snapshot = candidate.snapshot;
      break;
    }
    return store;
  }

  File _slot(int index) => File('${_directory.path}/$_channel-$index.bundle');

  Future<ContentSnapshot?> _readSlot(int slot) async {
    try {
      final file = await _slot(slot).open();
      try {
        final header = await file.read(4);
        if (header.length != 4) return null;
        final descriptorSize = ByteData.sublistView(header).getUint32(0);
        if (descriptorSize == 0 || descriptorSize > ContentBundle.maxBytes) {
          return null;
        }
        final checksum = await file.read(32);
        final raw = await file.read(descriptorSize);
        if (raw.length != descriptorSize ||
            sha256.convert(raw) != Digest(checksum)) {
          return null;
        }
        final bundle = ContentBundle.parse(utf8.decode(raw));
        final payloadSize = bundle.files.fold(
          0,
          (sum, file) => sum + file.bytes,
        );
        if (bundle.channel != _channel ||
            await file.length() != 36 + descriptorSize + payloadSize) {
          return null;
        }
        final files = <String, Uint8List>{};
        for (final entry in bundle.files) {
          final bytes = await file.read(entry.bytes);
          if (!_matches(entry, bytes)) return null;
          files[entry.path] = bytes;
        }
        return ContentSnapshot(bundle: bundle, files: files);
      } finally {
        await file.close();
      }
    } on IOException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> persist(ContentSnapshot snapshot) async {
    final bundle = snapshot.bundle;
    if (!bundle.canPromoteOver(
      _newestBundle,
      verified: true,
      appBuildCode: _appBuildCode,
      expectedChannel: _channel,
    )) {
      throw StateError('Incompatible or stale cached bundle.');
    }
    final descriptor = utf8.encode(jsonEncode(bundle.toJson()));
    if (descriptor.length > ContentBundle.maxBytes ||
        snapshot.files.length != bundle.files.length ||
        bundle.files.any(
          (entry) => !_matches(entry, snapshot.files[entry.path]),
        )) {
      throw const FormatException('Invalid snapshot payload.');
    }
    // Same revision retries must preserve the previous fallback slot.
    if (bundle.revision == _newestBundle?.revision) return;
    await _directory.create(recursive: true);
    // A single writer reuses this path even after process death.
    final pending = File('${_directory.path}/$_channel.pending');
    // Several refreshes can finish before the next launch. Keep the snapshot
    // that actually opened until a new session accepts its replacement.
    final slot = 1 - (_startupSlot ?? _lastWriteSlot);
    try {
      final file = await pending.open(mode: FileMode.write);
      try {
        final length = ByteData(4)..setUint32(0, descriptor.length);
        await file.writeFrom(length.buffer.asUint8List());
        await file.writeFrom(sha256.convert(descriptor).bytes);
        await file.writeFrom(descriptor);
        for (final entry in bundle.files) {
          await file.writeFrom(snapshot.files[entry.path]!);
        }
        await file.flush();
      } finally {
        await file.close();
      }
      await pending.rename(_slot(slot).path);
      _lastWriteSlot = slot;
      _newestBundle = bundle;
      _snapshot = snapshot;
    } finally {
      // Cleanup is best effort. Startup only considers finalized slot files.
      try {
        if (await pending.exists()) await pending.delete();
      } on FileSystemException {
        // Preserve the outcome of the attempted commit.
      }
    }
  }

  static bool _matches(ContentFileDigest entry, Uint8List? bytes) =>
      bytes != null &&
      bytes.length == entry.bytes &&
      sha256.convert(bytes).toString() == entry.sha256;
}
