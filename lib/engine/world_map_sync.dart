import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models/world_map_patch.dart';

enum MapSyncStatus { idle, checking, current, failed }

/// Keeps the latest complete world ready for the next game session.
class WorldMapSync extends ChangeNotifier {
  WorldMapSync({
    required List<String> cached,
    required this._persist,
    this._fetch = _download,
  }) {
    for (final source in cached.take(2)) {
      try {
        _latest = WorldMapPatch.parsePublished(source);
        _source = source;
        break;
      } on FormatException {
        // A previous revision can survive a malformed or incompatible entry.
      }
    }
  }

  static const _cacheKey = 'shadow_gates_world_v1';
  static final _url = Uri.https(
    'raw.githubusercontent.com',
    '/Taedj/Shadow-Gates/main/content/maps/world.json',
  );

  final Future<void> Function(List<String>) _persist;
  final Future<String> Function() _fetch;
  String? _source;
  WorldMapPatch? _latest;
  WorldMapPatch? get latest => _latest;
  MapSyncStatus _status = MapSyncStatus.idle;
  MapSyncStatus get status => _status;

  static Future<WorldMapSync> open() async {
    final preferences = SharedPreferencesAsync();
    List<String> cached;
    try {
      cached = await preferences.getStringList(_cacheKey) ?? const [];
    } catch (_) {
      cached = const [];
    }
    return WorldMapSync(
      cached: cached,
      persist: (revisions) => preferences.setStringList(_cacheKey, revisions),
    );
  }

  Future<void> refresh() async {
    if (_status == MapSyncStatus.checking) return;
    _status = MapSyncStatus.checking;
    notifyListeners();
    try {
      final source = await _fetch();
      final candidate = WorldMapPatch.parsePublished(source);
      final revision = _latest?.revision ?? 0;
      if (candidate.revision > revision) {
        // Store both versions in one write before exposing the new snapshot.
        await _persist([source, ?_source]);
        _source = source;
        _latest = candidate;
      }
      _status = candidate.revision < revision
          ? MapSyncStatus.failed
          : MapSyncStatus.current;
    } on Exception {
      _status = MapSyncStatus.failed;
    }
    notifyListeners();
  }

  static Future<String> _download() async {
    final client = HttpClient();
    try {
      return await _readWorld(client).timeout(const Duration(seconds: 8));
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _readWorld(HttpClient client) async {
    final request = await client.getUrl(_url);
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok ||
        response.contentLength > WorldMapPatch.maxBytes) {
      throw const HttpException('Invalid world response.');
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in response) {
      if (bytes.length + chunk.length > WorldMapPatch.maxBytes) {
        throw const FormatException('World exceeds size limit.');
      }
      bytes.add(chunk);
    }
    return utf8.decode(bytes.takeBytes());
  }
}
