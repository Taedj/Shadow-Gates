import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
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
    this._fetchBytes = _downloadBytes,
    this._decodeImage = _defaultDecode,
  }) {
    if (cachedManifest != null && cachedManifest.isNotEmpty) {
      try {
        _manifest = AssetManifest.parse(cachedManifest);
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
    return AssetSync(
      cachedManifest: cached,
      persistManifest: (raw) => prefs.setString(_cacheKey, raw),
    );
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

      var applied = 0;
      var failed = 0;
      // Load every asset independently so one broken or oversized file cannot
      // block later overrides from appearing in the game.
      await Future.wait(
        candidate.assets.values.map((entry) async {
          try {
            final loaded = await _applyEntry(entry);
            if (loaded) {
              applied++;
              notifyListeners();
            }
          } on Exception catch (error) {
            failed++;
            debugPrint('[AssetSync] Failed ${entry.slotId}: $error');
          } catch (error) {
            failed++;
            debugPrint('[AssetSync] Failed ${entry.slotId}: $error');
          }
        }),
      );

      _loadedOverrides = applied;
      _failureCount = failed;
      if (failed == 0) {
        if (candidate.revision > currentRev) {
          await _persistManifest(raw);
        }
        WorldArtAssets.retainOverrides(candidate.assets.keys.toSet());
        _manifest = candidate;
        _status = AssetSyncStatus.current;
      } else {
        // Keep the last complete manifest; successfully decoded overrides are
        // already registered and remain usable even when another asset failed.
        _status = AssetSyncStatus.failed;
      }
    } on Exception {
      _status = AssetSyncStatus.failed;
    }
    notifyListeners();
  }

  Future<bool> _applyEntry(AssetEntry entry) async {
    final bytes = await _fetchBytes(fileUrl(entry.file), AssetManifest.maxAssetBytes);
    if (bytes.length != entry.bytes) {
      throw FormatException('Size mismatch for ${entry.slotId}');
    }
    if (entry.sha256 != null && sha256.convert(bytes).toString() != entry.sha256!.toLowerCase()) {
      throw FormatException('Digest mismatch for ${entry.slotId}');
    }
    final audio = entry.file.endsWith('.wav');
    if (audio != entry.slotId.startsWith('sfx.') || (audio && bytes.length > 2000000)) {
      throw FormatException('Invalid media for ${entry.slotId}');
    }
    if (audio) {
      await SfxService.loadOverride(entry.slotId.substring(4), bytes);
      return true;
    }
    final image = await _decodeImage(bytes);
    WorldArtAssets.registerOverride(
      entry.slotId,
      image,
      meta: entry.spriteSheet,
      scale: entry.scale,
      anchorX: entry.anchorX,
      anchorY: entry.anchorY,
    );
    return true;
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
    final bytes = await _downloadBytes(url, AssetManifest.maxManifestBytes);
    return utf8.decode(bytes);
  }

  static Future<Uint8List> _downloadBytes(Uri url, int maxBytes) async {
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
