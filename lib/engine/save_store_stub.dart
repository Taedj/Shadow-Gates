const String legacyDesktopSavePath = 'shadow_gates_save.json';

/// Web stub — no legacy relative filesystem save exists on browsers.
String? loadLegacySave({String path = legacyDesktopSavePath}) => null;

/// Web stub — nothing to mark.
bool markLegacySaveMigrated({String path = legacyDesktopSavePath}) => true;
