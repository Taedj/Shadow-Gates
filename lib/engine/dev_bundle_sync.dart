import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, MethodChannel;

import '../core/i18n/app_locale.dart';
import '../core/models/asset_manifest.dart';
import '../core/models/content_bundle.dart';
import '../core/models/dev_bundle_documents.dart';
import '../core/models/engine_config.dart';
import '../core/models/game_catalog.dart';
import '../core/models/world_map_patch.dart';
import 'asset_sync.dart';
import 'content_bundle_manager.dart';
import 'content_snapshot_store.dart';
import 'sfx_service.dart';
import 'world_art_assets.dart';
import 'world_map_sync.dart';

/// Isolated development channel. No individual feed refreshes can race the
/// selected bundle, including when starting offline with built-in content.
class DevBundleSync {
  static const _host = MethodChannel('shadow_gates/maps');
  static const offlineCampaign =
      kDebugMode && bool.fromEnvironment('SG_OFFLINE_CAMPAIGN');

  static Future<WorldMapSync> openAndroid({AssetBundle? embedded}) async {
    final info = await _host.invokeMapMethod<String, Object?>('bundleStorage');
    if (info == null) throw const FormatException('Missing Android storage.');
    if (embedded != null &&
        info['packageId'] != 'com.shadowgates.shadow_gates.campaign') {
      throw StateError('The offline campaign requires its own Android app.');
    }
    Future<WorldMapSync> restore() => open(
      directory: Directory(info['directory'] as String),
      appBuildCode: info['versionCode'] as int,
      embedded: embedded,
    );
    if (embedded == null) return restore();

    // Stage the APK's assets before creating a controller or importing a save.
    // Once play starts, the same session pinning rules as a dev update apply.
    var sync = await restore();
    await sync.refresh();
    if (sync.queuedBundleRevision != null) {
      sync.dispose();
      sync = await restore();
    }
    if (sync.activeBundleRevision == null) {
      sync.dispose();
      throw const FormatException('No verified campaign snapshot.');
    }
    return sync;
  }

  static Future<WorldMapSync> open({
    required Directory directory,
    required int appBuildCode,
    Future<Uint8List> Function(Uri, int) download = AssetSync.downloadBytes,
    AssetBundle? embedded,
  }) async {
    Future<Uint8List> fetch(String path, int limit) async {
      if (embedded == null) return download(AssetSync.fileUrl(path), limit);
      final data = await embedded.load('campaign/$path');
      if (data.lengthInBytes > limit) {
        throw const FormatException('Oversized campaign asset.');
      }
      return Uint8List.sublistView(data);
    }

    _PreparedContent? active;
    final store = await ContentSnapshotStore.open(
      directory,
      appBuildCode: appBuildCode,
      accept: (candidate) async {
        try {
          active = await _PreparedContent.prepare(candidate);
          return true;
        } catch (error) {
          debugPrint('Skipping unusable cached bundle: $error');
          return false;
        }
      },
    );
    if (active == null) {
      await SfxService.loadBundle(const {}, activate: true);
    } else {
      active!.activate();
    }
    final installed = store.snapshot?.bundle;
    final initial = installed?.revision;
    return WorldMapSync.pinned(
      world: active?.world,
      activeBundleRevision: initial,
      activeManifestRevision: active?.manifestRevision,
      // Only the decoded startup snapshot is evidence of active content.
      activeBundleReport: installed == null || active == null
          ? null
          : jsonEncode({
              'report': 'sg-dev-v1',
              'buildCode': appBuildCode,
              'bundleId': installed.bundleId,
              'revision': initial,
              'worldRevision': active!.world.revision,
              'manifestRevision': active!.manifestRevision,
            }),
      checkBundle: () async {
        final raw = await fetch('channels/dev.json', ContentBundle.maxBytes);
        final candidate = ContentBundle.parse(utf8.decode(raw));
        final previous = store.snapshot;
        if (candidate.bundleId == '.' ||
            candidate.bundleId == '..' ||
            !candidate.canPromoteOver(
              previous?.bundle,
              verified: true,
              appBuildCode: appBuildCode,
            )) {
          throw const FormatException('Unsupported dev bundle.');
        }
        if (candidate.revision != previous?.bundle.revision) {
          final entries = {
            for (final entry in candidate.files) entry.path: entry,
          };
          final manager = ContentBundleManager(
            appBuildCode: appBuildCode,
            initialSnapshot: previous,
            fetchFile: (path) async {
              final entry = entries[path]!;
              final cached = previous?.files[path];
              if (cached != null &&
                  cached.length == entry.bytes &&
                  sha256.convert(cached).toString() == entry.sha256) {
                return cached;
              }
              return fetch('bundles/${candidate.bundleId}/$path', entry.bytes);
            },
            computeSha256: (bytes) => sha256.convert(bytes).toString(),
            persistSnapshot: (snapshot) async {
              await _PreparedContent.prepare(snapshot, probeOnly: true);
              await store.persist(snapshot);
            },
          )..pinActiveSession();
          final result = await manager.stageAndPromote(candidate);
          if (result.status != BundleStageStatus.stagedForNextSession) {
            throw FormatException(result.error ?? result.status.name);
          }
        }
        return candidate.revision == initial ? null : candidate.revision;
      },
    );
  }
}

/// All fallible work happens before any global registry is changed.
class _PreparedContent {
  _PreparedContent(
    this.world,
    this.manifestRevision,
    this.catalog,
    this.engine,
    this.strings,
  );

  final WorldMapPatch world;
  final int manifestRevision;
  final GameCatalog? catalog;
  final EngineConfig? engine;
  final Map<String, ({String? en, String? ar})> strings;
  final _images = <AssetEntry, ui.Image>{};

  static Future<_PreparedContent> prepare(
    ContentSnapshot snapshot, {
    bool probeOnly = false,
  }) async {
    final files = snapshot.files;
    String read(String path) {
      final bytes = files[path];
      if (bytes == null) throw FormatException('Missing $path');
      return utf8.decode(bytes);
    }

    final documents = DevBundleDocuments(read, files.keys.toSet());
    final clips = documents.checkFiles(snapshot.bundle, files);
    final prepared = _PreparedContent(
      documents.world,
      documents.manifest.revision,
      documents.catalog,
      documents.engine,
      documents.strings,
    );
    try {
      // Bound decoded image memory independently of compressed file size.
      var pixelsLeft = 24 * 1024 * 1024;
      for (final entry in documents.manifest.assets.values) {
        if (entry.slotId.startsWith('sfx.')) continue;
        final bytes = files[entry.file]!;
        final image = await _decode(entry, bytes, pixelsLeft);
        pixelsLeft -= image.width * image.height;
        if (probeOnly) {
          image.dispose();
        } else {
          prepared._images[entry] = image;
        }
      }
      // At startup activate the complete set, even when the author removed
      // every override. A background refresh can only probe the decoder.
      if (!probeOnly || clips.isNotEmpty) {
        await SfxService.loadBundle(clips, activate: !probeOnly);
      }
      return prepared;
    } catch (_) {
      prepared.dispose();
      rethrow;
    }
  }

  static Future<ui.Image> _decode(
    AssetEntry entry,
    Uint8List bytes,
    int pixelsLeft,
  ) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    ui.ImageDescriptor? info;
    ui.Codec? codec;
    try {
      info = await ui.ImageDescriptor.encoded(buffer);
      if (info.width * info.height > pixelsLeft ||
          info.width < (entry.spriteSheet?.columns ?? 1) ||
          info.height < (entry.spriteSheet?.rows ?? 1)) {
        throw FormatException('Invalid image dimensions: ${entry.slotId}');
      }
      codec = await info.instantiateCodec();
      if (codec.frameCount != 1) {
        throw const FormatException('Expected a single image or atlas.');
      }
      return (await codec.getNextFrame()).image;
    } finally {
      codec?.dispose();
      info?.dispose();
      buffer.dispose();
    }
  }

  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
  }

  void activate() {
    GameCatalog.active = catalog;
    EngineConfig.active = engine;
    WorldArtAssets.clearOverrides();
    _images.forEach((entry, image) {
      WorldArtAssets.registerOverride(
        entry.slotId,
        image,
        meta: entry.spriteSheet,
        scale: entry.scale,
        anchorX: entry.anchorX,
        anchorY: entry.anchorY,
      );
    });
    AppLocale.applyOverrides(strings);
  }
}
