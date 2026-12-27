import 'dart:convert';

/// Shared by the Android locale loader and the offline content validator.
class LocaleDocument {
  static const int maxBytes = 128 * 1024;

  static ({int revision, Map<String, ({String? en, String? ar})> strings})
  parse(String rawJson, {void Function(String key)? onMissingTranslation}) {
    if (rawJson.length > maxBytes || utf8.encode(rawJson).length > maxBytes) {
      throw const FormatException('Locale JSON exceeds max byte limit.');
    }
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Locale root must be a JSON object.');
    }
    final schemaVersion = decoded['schemaVersion'];
    final revision = decoded['revision'];
    if (schemaVersion is! int || schemaVersion != 1) {
      throw FormatException('Unsupported locale schemaVersion: $schemaVersion');
    }
    if (revision is! int || revision < 1) {
      throw FormatException('Invalid locale revision: $revision');
    }
    final rawStrings = decoded['strings'];
    if (rawStrings is! Map<String, dynamic>) {
      throw const FormatException('Locale strings field must be an object.');
    }
    final result = <String, ({String? en, String? ar})>{};
    for (final entry in rawStrings.entries) {
      if (entry.value is! Map<String, dynamic>) {
        throw FormatException(
          'Expected a translation pair for strings.${entry.key}.',
        );
      }
      final pair = entry.value as Map<String, dynamic>;
      final en = pair['en'];
      final ar = pair['ar'];
      if ((en != null && en is! String) || (ar != null && ar is! String)) {
        throw FormatException(
          'Invalid translation text for strings.${entry.key}.',
        );
      }
      final cleanEn = en is String && en.trim().isNotEmpty ? en : null;
      final cleanAr = ar is String && ar.trim().isNotEmpty ? ar : null;
      if (cleanEn == null || cleanAr == null) {
        onMissingTranslation?.call(entry.key);
      }
      if (cleanEn != null || cleanAr != null) {
        result[entry.key] = (en: cleanEn, ar: cleanAr);
      }
    }
    return (revision: revision, strings: result);
  }
}
