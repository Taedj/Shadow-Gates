import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/app_locale.dart';
import '../core/i18n/locale_document.dart';

enum LocaleSyncStatus { idle, checking, current, failed }

/// Fetches, validates, and caches `content/locale/strings.json` from
/// `Taedj/Shadow-Gates`, applying live AR/EN string overrides into [AppLocale]
/// while falling back seamlessly to bundled strings offline.
class LocaleSync extends ChangeNotifier {
  LocaleSync({
    String? cachedJson,
    required this._persistJson,
    this._fetchText = _downloadText,
  }) {
    if (cachedJson != null && cachedJson.isNotEmpty) {
      try {
        final parsed = parseStringsJson(cachedJson);
        _revision = parsed.revision;
        _loadedCount = parsed.strings.length;
        AppLocale.applyOverrides(parsed.strings);
      } on FormatException {
        // Keep bundled strings if cached locale JSON is corrupt.
      }
    }
  }

  static const int maxBytes = LocaleDocument.maxBytes;
  static const _cacheKey = 'shadow_gates_locale_v1';
  static final stringsUrl = Uri.https(
    'raw.githubusercontent.com',
    '/Taedj/Shadow-Gates/main/content/locale/strings.json',
  );

  final Future<void> Function(String json) _persistJson;
  final Future<String> Function(Uri url) _fetchText;

  int _revision = 0;
  int get revision => _revision;

  int _loadedCount = 0;
  int get loadedCount => _loadedCount;

  LocaleSyncStatus _status = LocaleSyncStatus.idle;
  LocaleSyncStatus get status => _status;

  static Future<LocaleSync> open() async {
    final prefs = SharedPreferencesAsync();
    String? cached;
    try {
      cached = await prefs.getString(_cacheKey);
    } catch (_) {
      cached = null;
    }
    return LocaleSync(
      cachedJson: cached,
      persistJson: (raw) => prefs.setString(_cacheKey, raw),
    );
  }

  static ({int revision, Map<String, ({String? en, String? ar})> strings})
  parseStringsJson(String rawJson) => LocaleDocument.parse(rawJson);

  Future<void> refresh() async {
    if (_status == LocaleSyncStatus.checking) return;
    _status = LocaleSyncStatus.checking;
    notifyListeners();
    try {
      final raw = await _fetchText(stringsUrl);
      final parsed = parseStringsJson(raw);
      if (parsed.revision < _revision) {
        _status = LocaleSyncStatus.failed;
        notifyListeners();
        return;
      }
      if (parsed.revision > _revision) {
        await _persistJson(raw);
        AppLocale.applyOverrides(parsed.strings);
        _revision = parsed.revision;
        _loadedCount = parsed.strings.length;
      }
      _status = LocaleSyncStatus.current;
    } on Exception {
      _status = LocaleSyncStatus.failed;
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
          response.contentLength > maxBytes) {
        throw HttpException('Invalid locale response: ${response.statusCode}');
      }
      final buffer = BytesBuilder(copy: false);
      await for (final chunk in response) {
        if (buffer.length + chunk.length > maxBytes) {
          throw const FormatException('Locale JSON exceeds max byte limit.');
        }
        buffer.add(chunk);
      }
      return utf8.decode(buffer.takeBytes());
    } finally {
      client.close(force: true);
    }
  }
}
