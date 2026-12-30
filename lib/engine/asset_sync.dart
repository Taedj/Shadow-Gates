import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/asset_manifest.dart';
import 'sfx_service.dart';
import 'world_art_assets.dart';

enum AssetSyncStatus { idle, checking, current, failed }

/// Fetches and caches `content/assets/manifest.json` and attached image assets
/// from `Taedj/Shadow-Gates`, registering decoded `ui.Image` overrides into
/// [WorldArtAssets] while keeping bundled/procedural fallbacks safe offline.
class AssetSync extends ChangeNotifier {
  AssetSync({
    String? cachedManifest,
    required this._persistManifest,
    this._fetchText = _downloadText,
    this._fetchBytes = downloadBytes,
    this._decodeImage = _defaultDecode,
    this._mediaDirectory,
  }) {
    if (cachedManifest != null && cachedManifest.isNotEmpty) {
      try {
        _manifest = AssetManifest.parse(cachedManifest);
        _storedRaw = cachedManifest;
      } on FormatException {
        // Keep bundled defaults if cached manifest is corrupt or incompatible.
      }
    }
  }

  static const _cacheKey = 'shadow_gates_assets_manifest_v1';
  static final manifestUrl = Uri.https(
    'raw.githubusercontent.com',
    '/Taedj/Shadow-Gates/main/content/assets/manifest.json',
  );

  static Uri fileUrl(String relativePath) {
    final clean = relativePath.startsWith('/') ? relativePath.substring(1) : relativePath;
    return Uri.https('raw.githubusercontent.com', '/Taedj/Shadow-Gates/main/$clean');
  }

  final Future<void> Function(String manifestJson) _persistManifest;
  final Future<String> Function(Uri url) _fetchText;
  final Future<Uint8List> Function(Uri url, int maxBytes) _fetchBytes;
  final Future<ui.Image> Function(Uint8List bytes) _decodeImage;
  final Directory? _mediaDirectory;
  String? _storedRaw;
  String? _activeRaw;

  AssetManifest? _manifest;
  AssetManifest? get manifest => _manifest;

  AssetSyncStatus _status = AssetSyncStatus.idle;
  AssetSyncStatus get status => _status;

  int _loadedOverrides = 0;
  int get loadedOverrides => _loadedOverrides;

  int _failureCount = 0;
  int get failureCount => _failureCount;

  static Future<AssetSync> open() async {
    final prefs = SharedPreferencesAsync();
    String? cached;
    try {
      cached = await prefs.getString(_cacheKey);
    } catch (_) {
      cached = null;
    }
    Directory? directory;
    try {
      const channel = MethodChannel('shadow_gates/maps');
      final info = await channel.invokeMapMethod<String, Object?>('bundleStorage');
      if (info?['directory'] case final String path) {
        directory = Directory('$path/standard-media');
      }
    } on Exception catch (error) {
      debugPrint('Private media storage unavailable: $error');
    }
    final sync = AssetSync(
      cachedManifest: cached,
      mediaDirectory: directory,
      persistManifest: (raw) => prefs.setString(_cacheKey, raw),
    );
    await sync.restoreMedia();
    return sync;
  }

  /// Restore before a network refresh. An old manifest-only installation
  /// fills its missing files the first time it connects.
  Future<void> restoreMedia() async {
    final cached = _manifest;
    if (cached == null || _mediaDirectory == null || _status != AssetSyncStatus.idle) return;
    _status = AssetSyncStatus.checking;
    try {
      await _stageMedia(cached, _storedRaw!, offline: true);
      _status = AssetSyncStatus.current;
    } catch (error) {
      _status = AssetSyncStatus.failed;
      debugPrint('Skipping incomplete cached media: $error');
    }
  }

  Future<void> refresh() async {
    if (_status == AssetSyncStatus.checking) return;
    _failureCount = 0;
    _status = AssetSyncStatus.checking;
    notifyListeners();
    try {
      final raw = await _fetchText(manifestUrl);
      final candidate = AssetManifest.parse(raw);
      final currentRev = _manifest?.revision ?? 0;
      if (candidate.revision < currentRev) {
        _failureCount = 0;
        _status = AssetSyncStatus.failed;
        notifyListeners();
        return;
      }

      if (_mediaDirectory == null || raw != _activeRaw) {
        await _stageMedia(candidate, raw, offline: false);
      }
      _status = AssetSyncStatus.current;
    } catch (error) {
      debugPrint('[AssetSync] $error');
      _status = AssetSyncStatus.failed;
    }
    notifyListeners();
  }

  Future<void> _stageMedia(AssetManifest candidate, String raw, {required bool offline}) async {
    final directory = _mediaDirectory;
    final images = <AssetEntry, ui.Image>{};
    final clips = <String, Uint8List>{};
    final keep = <String>{};
    var failures = 0;
    try {
      if (!offline) await directory?.create(recursive: true);
      // A single writer per refresh also handles multiple slots sharing one file.
      for (final entry in candidate.assets.values) {
        try {
          final file = directory == null ? null : _cacheFile(directory, candidate.revision, entry);
          if (file != null) keep.add(file.uri.pathSegments.last);
          final bytes = await _readEntry(entry, file, offline);
          if (entry.file.endsWith('.wav')) {
            final clip = entry.slotId.substring(4);
            if (directory == null || !kDebugMode) {
              await SfxService.loadOverride(clip, bytes);
            } else {
              clips[clip] = bytes;
            }
          } else {
            images[entry] = await _decodeImage(bytes);
          }
        } catch (error) {
          failures++;
          if (offline || directory != null) rethrow;
          debugPrint('[AssetSync] Failed ${entry.slotId}: $error');
        }
      }
      if (failures > 0) {
        // Hosts without private storage may still show partial art on first use.
        if (_manifest == null) {
          images.forEach(_register);
          images.clear();
        }
        throw const FormatException('Incomplete media update.');
      }
      final batchAudio = directory != null && kDebugMode &&
          (clips.isNotEmpty || _manifest?.assets.keys.any((id) => id.startsWith('sfx.')) == true);
      if (!offline) {
        if (batchAudio && clips.isNotEmpty) await SfxService.loadBundle(clips, activate: false);
        if (candidate.revision > (_manifest?.revision ?? 0) || directory != null) {
          await _persistManifest(raw);
        }
      }
      if (batchAudio) {
        try {
          await SfxService.loadBundle(clips, activate: true);
        } catch (_) {
          if (!offline) await _persistManifest(_storedRaw ?? '');
          rethrow;
        }
      }
      WorldArtAssets.retainOverrides(candidate.assets.keys.toSet());
      images.forEach(_register);
      images.clear();
      _manifest = candidate;
      _storedRaw = raw;
      _activeRaw = raw;
      _loadedOverrides = candidate.assets.length;
      if (!offline && directory != null) await _pruneMedia(directory, keep);
    } catch (_) {
      _failureCount = failures == 0 ? 1 : failures;
      if (directory == null && failures > 0) _loadedOverrides = candidate.assets.length - failures;
      rethrow;
    } finally {
      for (final image in images.values) {
        image.dispose();
      }
    }
  }

  // Published hashes permit reuse across revisions. Older unsigned entries
  // are scoped to a single manifest revision and checked against a local digest.
  static File _cacheFile(Directory directory, int revision, AssetEntry entry) {
    final id = entry.sha256?.toLowerCase() ??
        sha256.convert(utf8.encode('$revision/${entry.slotId}/${entry.file}')).toString();
    return File('${directory.path}/$id.media');
  }

  Future<Uint8List> _readEntry(AssetEntry entry, File? file, bool offline) async {
    final audio = entry.file.endsWith('.wav');
    if (audio != entry.slotId.startsWith('sfx.') || (audio && entry.bytes > 2000000)) {
      throw FormatException('Invalid media for ${entry.slotId}');
    }
    final expected = entry.sha256?.toLowerCase();
    // Without a published digest, only the persisted manifest can vouch for
    // the file. Retry failed unsigned downloads instead of pinning bad data.
    if (file != null && (offline || expected != null) &&
        await file.exists() && await file.length() == entry.bytes + 32) {
      final stored = await file.readAsBytes();
      final payload = Uint8List.sublistView(stored, 32);
      final digest = sha256.convert(payload);
      if (digest == Digest(stored.sublist(0, 32)) &&
          (expected == null || digest.toString() == expected)) {
        return payload;
      }
    }
    if (offline) throw FormatException('Missing cached media: ${entry.slotId}');
    final bytes = await _fetchBytes(fileUrl(entry.file), entry.bytes);
    if (bytes.length != entry.bytes) {
      throw FormatException('Size mismatch for ${entry.slotId}');
    }
    final digest = sha256.convert(bytes);
    if (expected != null && digest.toString() != expected) {
      throw FormatException('Digest mismatch for ${entry.slotId}');
    }
    if (file != null) {
      final pending = File('${file.path}.pending');
      final payload = BytesBuilder(copy: false)..add(digest.bytes)..add(bytes);
      await pending.writeAsBytes(payload.takeBytes(), flush: true);
      await pending.rename(file.path);
    }
    return bytes;
  }

  static Future<void> _pruneMedia(Directory directory, Set<String> keep) async {
    final owned = RegExp(r'^[a-f0-9]{64}\.media(?:\.pending)?$');
    try {
      await for (final file in directory.list(followLinks: false)) {
        final name = file.uri.pathSegments.last;
        if (file is File && owned.hasMatch(name) && !keep.contains(name)) {
          await file.delete();
        }
      }
    } on FileSystemException {
      // A later successful refresh can retry cleanup.
    }
  }

  static void _register(AssetEntry entry, ui.Image image) {
    WorldArtAssets.registerOverride(
      entry.slotId,
      image,
      meta: entry.spriteSheet,
      scale: entry.scale,
      anchorX: entry.anchorX,
      anchorY: entry.anchorY,
    );
  }

  static Future<ui.Image> _defaultDecode(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  static Future<String> _downloadText(Uri url) async {
    final bytes = await downloadBytes(url, AssetManifest.maxManifestBytes);
    return utf8.decode(bytes);
  }

  static Future<Uint8List> downloadBytes(Uri url, int maxBytes) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(url).timeout(const Duration(seconds: 8));
      request.followRedirects = false;
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != HttpStatus.ok ||
          response.contentLength > maxBytes) {
        throw HttpException('Invalid asset response: ${response.statusCode}');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(const Duration(seconds: 8))) {
        if (buffer.length + chunk.length > maxBytes) {
          throw const FormatException('Asset exceeds max byte limit.');
        }
        buffer.add(chunk);
      }
      return buffer.takeBytes();
    } finally {
      client.close(force: true);
    }
  }
}
