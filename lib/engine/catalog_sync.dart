import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/game_catalog.dart';

enum ContentSyncStatus { idle, checking, current, failed }

/// Fetches, validates, and caches `content/gameplay/catalog.json` from
/// `Taedj/Shadow-Gates`, applying live gameplay tuning overrides into
/// [GameCatalog.active] while staying safe offline with compiled defaults.
class CatalogSync extends ChangeNotifier {
  CatalogSync({
    String? cachedJson,
    required this._persistJson,
    this._fetchText = _downloadText,
  }) {
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final parsed = GameCatalog.parse(cachedJson);
        _catalog = parsed;
        GameCatalog.apply(parsed);
      } on FormatException {
        // Keep compiled defaults if cached catalog is corrupt or incompatible.
      }
    }
  }

  static const _cacheKey = 'shadow_gates_catalog_v1';
  static final catalogUrl = Uri.https(
    'raw.githubusercontent.com',
    '/Taedj/Shadow-Gates/main/content/gameplay/catalog.json',
  );

  final Future<void> Function(String json) _persistJson;
  final Future<String> Function(Uri url) _fetchText;

  GameCatalog? _catalog;
  GameCatalog? get catalog => _catalog;

  ContentSyncStatus _status = ContentSyncStatus.idle;
  ContentSyncStatus get status => _status;

  static Future<CatalogSync> open() async {
    final prefs = SharedPreferencesAsync();
    String? cached;
    try {
      cached = await prefs.getString(_cacheKey);
    } catch (_) {
      cached = null;
    }
    return CatalogSync(
      cachedJson: cached,
      persistJson: (raw) => prefs.setString(_cacheKey, raw),
    );
  }

  Future<void> refresh() async {
    if (_status == ContentSyncStatus.checking) return;
    _status = ContentSyncStatus.checking;
    notifyListeners();
    try {
      final raw = await _fetchText(catalogUrl);
      final candidate = GameCatalog.parse(raw);
      final currentRev = _catalog?.revision ?? 0;
      if (candidate.revision < currentRev) {
        _status = ContentSyncStatus.failed;
        notifyListeners();
        return;
      }
      if (candidate.revision > currentRev) {
        await _persistJson(raw);
        _catalog = candidate;
        GameCatalog.apply(candidate);
      }
      _status = ContentSyncStatus.current;
    } on Exception {
      _status = ContentSyncStatus.failed;
    }
    notifyListeners();
  }

  static Future<String> _downloadText(Uri url) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(url).timeout(const Duration(seconds: 8));
      request.followRedirects = false;
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != HttpStatus.ok ||
          response.contentLength > GameCatalog.maxBytes) {
        throw HttpException('Invalid catalog response: ${response.statusCode}');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (buffer.length + chunk.length > GameCatalog.maxBytes) {
          throw const FormatException('Catalog exceeds max byte limit.');
        }
        buffer.add(chunk);
      }
      return utf8.decode(buffer.takeBytes());
    } finally {
      client.close(force: true);
    }
  }
}
