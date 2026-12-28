import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/engine_config.dart';

enum EngineSyncStatus { idle, checking, current, failed }

/// Fetches, validates, and caches `content/gameplay/engine.json` from
/// `Taedj/Shadow-Gates`, applying live Engine Studio overrides into
/// [EngineConfig.active] while remaining safe offline with compiled defaults.
class EngineSync extends ChangeNotifier {
  EngineSync({
    String? cachedJson,
    required this._persistJson,
    this._fetchText = _downloadText,
  }) {
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final parsed = EngineConfig.parse(cachedJson);
        _config = parsed;
        EngineConfig.apply(parsed);
      } on FormatException {
        // Keep compiled defaults if cached engine.json is corrupt or incompatible.
      }
    }
  }

  static const _cacheKey = 'shadow_gates_engine_v1';
  static final engineUrl = Uri.https(
    'raw.githubusercontent.com',
    '/Taedj/Shadow-Gates/main/content/gameplay/engine.json',
  );

  final Future<void> Function(String json) _persistJson;
  final Future<String> Function(Uri url) _fetchText;

  EngineConfig? _config;
  EngineConfig? get config => _config;

  EngineSyncStatus _status = EngineSyncStatus.idle;
  EngineSyncStatus get status => _status;

  static Future<EngineSync> open() async {
    final prefs = SharedPreferencesAsync();
    String? cached;
    try {
      cached = await prefs.getString(_cacheKey);
    } catch (_) {
      cached = null;
    }
    return EngineSync(
      cachedJson: cached,
      persistJson: (raw) => prefs.setString(_cacheKey, raw),
    );
  }

  Future<void> refresh() async {
    if (_status == EngineSyncStatus.checking) return;
    _status = EngineSyncStatus.checking;
    notifyListeners();
    try {
      final raw = await _fetchText(engineUrl);
      final candidate = EngineConfig.parse(raw);
      final currentRev = _config?.revision ?? 0;
      if (candidate.revision < currentRev) {
        _status = EngineSyncStatus.failed;
        notifyListeners();
        return;
      }
      if (candidate.revision > currentRev) {
        await _persistJson(raw);
        _config = candidate;
        EngineConfig.apply(candidate);
      }
      _status = EngineSyncStatus.current;
    } on Exception {
      _status = EngineSyncStatus.failed;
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
          response.contentLength > EngineConfig.maxBytes) {
        throw HttpException('Invalid engine.json response: ${response.statusCode}');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (buffer.length + chunk.length > EngineConfig.maxBytes) {
          throw const FormatException('engine.json exceeds max byte limit.');
        }
        buffer.add(chunk);
      }
      return utf8.decode(buffer.takeBytes());
    } finally {
      client.close(force: true);
    }
  }
}
