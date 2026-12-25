import 'dart:io';

import 'package:flutter/foundation.dart';

/// Default relative path of the legacy desktop save file.
///
/// This path is resolved against the process working directory, which is a
/// known limitation of the pre-Milestone-1 desktop save reader. The file is
/// never deleted or overwritten by migration; a sibling `.migrated` marker
/// records that its contents were successfully persisted elsewhere.
const String legacyDesktopSavePath = 'shadow_gates_save.json';

File legacySaveFile(String path) => File(path);

File legacySaveMarkerFile(String path) => File('$path.migrated');

/// Reads the legacy desktop save file, if it exists and has not already been
/// migrated. Throws on filesystem errors so callers can report them.
String? loadLegacySave({String path = legacyDesktopSavePath}) {
  if (Platform.isAndroid || Platform.isIOS) {
    // Relative working-directory paths are not writable/reliable on mobile.
    return null;
  }
  final marker = legacySaveMarkerFile(path);
  try {
    if (marker.existsSync()) return null;
    final file = legacySaveFile(path);
    if (file.existsSync()) {
      return file.readAsStringSync();
    }
  } catch (e) {
    debugPrint('[SaveStore] Legacy save read failed: $e');
    rethrow;
  }
  return null;
}

/// Writes a non-destructive marker next to the legacy file after the migrated
/// save has been confirmed persisted. Returns false if the marker could not be
/// written. The original legacy file is preserved either way.
bool markLegacySaveMigrated({String path = legacyDesktopSavePath}) {
  if (Platform.isAndroid || Platform.isIOS) return true;
  try {
    final marker = legacySaveMarkerFile(path);
    if (marker.existsSync()) return true;
    marker.writeAsStringSync(
      'Migrated to SharedPreferences key shadow_gates_save_v1.\n',
      flush: true,
    );
    return true;
  } catch (e) {
    debugPrint('[SaveStore] Legacy migration marker write failed: $e');
    return false;
  }
}
