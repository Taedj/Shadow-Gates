import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/systems/simulation.dart';
import 'save_store_stub.dart'
    if (dart.library.io) 'save_store_io.dart'
    as legacy_io;

/// Lifecycle state of the most recent save request cycle.
enum SaveStatus {
  /// Nothing is pending and the last known state is persisted.
  idle,

  /// A write is currently in flight.
  saving,

  /// A bounded retry is waiting for its backoff delay.
  retrying,

  /// All bounded retries were exhausted; unsaved data remains in memory.
  failed,
}

/// Result of the one-time legacy desktop save migration during [SaveStore.init].
enum LegacyMigrationResult {
  /// No legacy file was needed/found, or SharedPreferences already had a save.
  notNeeded,

  /// Legacy data was validated and confirmed persisted to SharedPreferences.
  success,

  /// The legacy file existed but could not be read.
  readFailed,

  /// The legacy file was unreadable as a valid version-1 save.
  invalidJson,

  /// The legacy file was valid but persisting it to SharedPreferences failed.
  persistFailed,

  /// The legacy save was persisted, but the non-destructive `.migrated` marker
  /// could not be written, so a future launch could re-read the legacy file.
  markerFailed,
}

typedef SaveStoreReader = Future<String?> Function(String key);
typedef SaveStoreWriter = Future<bool> Function(String key, String value);
typedef LegacySaveLoader = String? Function();
typedef LegacySaveMarker = bool Function();
typedef SaveLoadValidator = String? Function(String raw);

class _SaveWaiter {
  _SaveWaiter(this.seq);

  final int seq;
  final Completer<bool> completer = Completer<bool>();
}

/// Cross-platform persistent save store backed by [SharedPreferences]:
/// - Android: SharedPreferences (app-private internal storage)
/// - iOS: NSUserDefaults (app-private)
/// - Windows/Linux: AppData / XDG data directory via path_provider
/// - Web: Browser localStorage
///
/// Saves are serialized through a latest-wins writer with bounded retry/backoff.
/// [load] only exposes confirmed persisted data; pending/failed state is tracked
/// explicitly through [hasPendingSave], [saveStatus], and [lastError].
abstract class SaveStore {
  static const String saveKey = 'shadow_gates_save_v1';

  /// Separate slot used only when recovery explicitly preserves an unreadable
  /// active save before the player starts a new game.
  static const String recoveryBackupKey =
      'shadow_gates_save_v1_corrupt_backup';

  /// Bumped whenever observable save lifecycle state changes so UI can react
  /// to real persistence outcomes without polling.
  static final ValueNotifier<int> changes = ValueNotifier<int>(0);

  static const String _legacyMarkerWarning =
      'Legacy save persisted, but the migration marker could not be written.';

  static const List<Duration> _defaultRetryDelays = [
    Duration(milliseconds: 500),
    Duration(seconds: 1),
    Duration(seconds: 2),
  ];

  static SharedPreferences? _prefs;

  /// Last JSON confirmed persisted (read at init or written successfully).
  static String? _persistedJson;

  /// Latest payload requested by [save]; remains dirty until persisted.
  static String? _latestRequestedJson;

  static int _requestCounter = 0;
  static int _latestRequestSeq = 0;
  static int _persistedSeq = 0;

  /// Sequence number of the newest failed write. An older success must never
  /// clear an error recorded for a newer request.
  static int _errorSeq = 0;

  static bool _writeInFlight = false;
  static bool _initialized = false;
  static bool _legacyMarkerPending = false;
  static SaveStatus _saveStatus = SaveStatus.idle;
  static Timer? _retryTimer;
  static final List<_SaveWaiter> _waiters = [];

  static String? lastError;
  static DateTime? lastSavedAt;
  static bool recoveryBackupSaved = false;
  static LegacyMigrationResult legacyMigrationResult =
      LegacyMigrationResult.notNeeded;

  static SaveStoreReader? _readerOverride;
  static SaveStoreWriter? _writerOverride;
  static LegacySaveLoader? _legacyLoaderOverride;
  static LegacySaveMarker? _legacyMarkerOverride;
  static SaveLoadValidator? _validatorOverride;
  static List<Duration>? _retryDelaysOverride;

  static bool get isInitialized => _initialized;
  static SaveStatus get saveStatus => _saveStatus;

  /// True while the newest requested payload has not been confirmed persisted.
  static bool get hasPendingSave =>
      _latestRequestedJson != null && _latestRequestSeq > _persistedSeq;

  static List<Duration> get _retryDelays =>
      _retryDelaysOverride ?? _defaultRetryDelays;

  static void _notifyChanged() {
    changes.value = changes.value + 1;
  }

  /// Must be called once during app startup before `runApp`.
  static Future<void> init() async {
    _retryTimer?.cancel();
    _retryTimer = null;
    lastError = null;
    legacyMigrationResult = LegacyMigrationResult.notNeeded;
    _legacyMarkerPending = false;
    recoveryBackupSaved = false;

    _persistedJson = null;
    try {
      _persistedJson = await _readPersisted();
    } catch (e, st) {
      lastError = 'SaveStore.init failed: $e';
      debugPrint('[SaveStore] $lastError\n$st');
      _initialized = false;
      _notifyChanged();
      return;
    }

    try {
      // Backward-compatible one-time migration from legacy desktop file.
      if (_persistedJson == null || _persistedJson!.isEmpty) {
        _persistedJson = null;
        String? legacyJson;
        try {
          legacyJson = _loadLegacy();
        } catch (e, st) {
          legacyMigrationResult = LegacyMigrationResult.readFailed;
          lastError = 'Legacy save read failed: $e';
          debugPrint('[SaveStore] $lastError\n$st');
          _initialized = true;
          _notifyChanged();
          return;
        }

        if (legacyJson != null && legacyJson.isNotEmpty) {
          final validator =
              _validatorOverride ?? GameSimulation.validateSaveJson;
          String? validationError;
          try {
            validationError = validator(legacyJson);
          } catch (e) {
            validationError = '$e';
          }
          if (validationError != null) {
            legacyMigrationResult = LegacyMigrationResult.invalidJson;
            lastError = 'Legacy save validation failed: $validationError';
            debugPrint('[SaveStore] $lastError');
            _initialized = true;
            _notifyChanged();
            return;
          }

          _persistedJson = legacyJson;
          _legacyMarkerPending = true;
          var migrated = false;
          try {
            migrated = await _writePersisted(legacyJson);
          } catch (e, st) {
            debugPrint(
              '[SaveStore] Legacy save migration write threw: $e\n$st',
            );
            migrated = false;
          }
          if (!migrated) {
            legacyMigrationResult = LegacyMigrationResult.persistFailed;
            lastError =
                'Failed to migrate legacy save file to SharedPreferences.';
            debugPrint('[SaveStore] $lastError');
            _initialized = true;
            _notifyChanged();
            return;
          }

          // Migration success is defined as: valid legacy JSON confirmed
          // persisted by a successful write. The original file is untouched.
          legacyMigrationResult = LegacyMigrationResult.success;
          lastError = null;
          _attemptMarkLegacy(0);
        }
      }

      _persistedSeq = 0;
      _latestRequestSeq = 0;
      _initialized = true;
      _notifyChanged();
    } catch (e, st) {
      lastError = 'SaveStore.init failed: $e';
      debugPrint('[SaveStore] $lastError\n$st');
      _initialized = false;
      _notifyChanged();
    }
  }

  /// Returns the latest confirmed persisted save JSON, never an unconfirmed
  /// write from a failed or in-flight save.
  static String? load() => _persistedJson;

  /// Re-reads the active save slot from storage without writing anything.
  /// Used by corrupt-save recovery to retry loading after external repair.
  static Future<String?> reloadPersisted() async {
    final raw = await _readKey(saveKey);
    _persistedJson = raw;
    _notifyChanged();
    return raw;
  }

  /// Preserves [raw] in a separate non-active slot so a corrupt original is
  /// never lost when the player explicitly starts a new game.
  static Future<bool> preserveRecoveryBackup(String raw) async {
    try {
      final ok = await _writeKey(recoveryBackupKey, raw);
      if (ok) {
        recoveryBackupSaved = true;
        _notifyChanged();
      }
      return ok;
    } catch (e, st) {
      debugPrint('[SaveStore] preserveRecoveryBackup failed: $e\n$st');
      return false;
    }
  }

  /// Requests [json] to be persisted.
  ///
  /// Completion is `true` when this payload (or a newer requested payload that
  /// superseded it) is confirmed persisted, and `false` if the latest write
  /// cycle failed after exhausting its bounded retries. Returned futures never
  /// complete with an error.
  static Future<bool> save(String json) {
    final seq = ++_requestCounter;
    final wasClean =
        !_writeInFlight &&
        _retryTimer == null &&
        !hasPendingSave &&
        _saveStatus != SaveStatus.failed;
    _latestRequestSeq = seq;
    _latestRequestedJson = json;
    final waiter = _SaveWaiter(seq);
    _waiters.add(waiter);

    // Redundant write of already-confirmed data while idle.
    if (wasClean && _persistedJson != null && json == _persistedJson) {
      _persistedSeq = seq;
      if (seq >= _errorSeq) {
        _errorSeq = 0;
        lastError = null;
      }
      _saveStatus = SaveStatus.idle;
      _attemptMarkLegacy(seq);
      _resolveWaitersUpTo(seq, true);
      _notifyChanged();
      return waiter.completer.future;
    }

    // A newer request supersedes any pending backoff timer.
    _retryTimer?.cancel();
    _retryTimer = null;

    if (_writeInFlight) {
      // The in-flight write completion will observe the newer sequence and
      // start this payload next. Never overlap platform writes.
      _saveStatus = SaveStatus.saving;
      _notifyChanged();
      return waiter.completer.future;
    }

    _startWrite(json, seq, 0);
    return waiter.completer.future;
  }

  /// Explicitly retries the newest pending payload after a failure or while
  /// waiting; clears a stale marker warning when no data is pending.
  static Future<bool> retryPending() {
    if (hasPendingSave && _latestRequestedJson != null) {
      return save(_latestRequestedJson!);
    }
    if (_legacyMarkerPending) {
      _attemptMarkLegacy(_requestCounter);
      _notifyChanged();
    }
    return Future<bool>.value(lastError == null);
  }

  /// Waits until no write or retry timer is active. Test-only helper.
  @visibleForTesting
  static Future<void> waitForIdle() async {
    var guard = 0;
    while (_writeInFlight || _retryTimer != null || _waiters.isNotEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
      if (++guard > 20000) break;
    }
  }

  static void _startWrite(String json, int seq, int attempt) {
    _writeInFlight = true;
    _saveStatus = attempt == 0 ? SaveStatus.saving : SaveStatus.retrying;
    _notifyChanged();
    unawaited(_performWrite(json, seq, attempt));
  }

  static Future<void> _performWrite(String json, int seq, int attempt) async {
    var ok = false;
    String? error;
    try {
      ok = await _writePersisted(json);
      if (!ok) error = 'SharedPreferences.setString returned false.';
    } catch (e, st) {
      error = 'SaveStore.save failed: $e';
      debugPrint('[SaveStore] $error\n$st');
    }

    _writeInFlight = false;

    if (ok) {
      _persistedJson = json;
      _persistedSeq = seq;
      lastSavedAt = DateTime.now();
      if (seq >= _errorSeq) {
        _errorSeq = 0;
        lastError = null;
      }
      _resolveWaitersUpTo(seq, true);

      if (_latestRequestSeq > seq && _latestRequestedJson != null) {
        _notifyChanged();
        _startWrite(_latestRequestedJson!, _latestRequestSeq, 0);
        return;
      }

      _saveStatus = SaveStatus.idle;
      _attemptMarkLegacy(seq);
      _notifyChanged();
      return;
    }

    final failure = error ?? 'SaveStore.save failed.';
    debugPrint('[SaveStore] $failure');
    if (seq >= _errorSeq) {
      _errorSeq = seq;
      lastError = failure;
    }

    if (_latestRequestSeq > seq && _latestRequestedJson != null) {
      // Do not retry a stale payload; immediately start the newer payload.
      _startWrite(_latestRequestedJson!, _latestRequestSeq, 0);
      return;
    }

    final delays = _retryDelays;
    if (attempt < delays.length) {
      _saveStatus = SaveStatus.retrying;
      _notifyChanged();
      _retryTimer?.cancel();
      _retryTimer = Timer(delays[attempt], () {
        _retryTimer = null;
        if (_writeInFlight) return;
        if (_latestRequestSeq != seq || _latestRequestedJson != json) return;
        _startWrite(json, seq, attempt + 1);
      });
      return;
    }

    _saveStatus = SaveStatus.failed;
    _resolveWaitersUpTo(seq, false);
    _notifyChanged();
  }

  static void _resolveWaitersUpTo(int seq, bool result) {
    final resolved = <_SaveWaiter>[];
    for (final waiter in _waiters) {
      if (waiter.seq <= seq) {
        if (!waiter.completer.isCompleted) {
          waiter.completer.complete(result);
        }
        resolved.add(waiter);
      }
    }
    _waiters.removeWhere(resolved.contains);
  }

  static Future<String?> _readPersisted() => _readKey(saveKey);

  static Future<String?> _readKey(String key) async {
    final reader = _readerOverride;
    if (reader != null) return reader(key);
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    await prefs.reload();
    return prefs.getString(key);
  }

  static Future<bool> _writePersisted(String json) =>
      _writeKey(saveKey, json);

  static Future<bool> _writeKey(String key, String value) async {
    final writer = _writerOverride;
    if (writer != null) return writer(key, value);
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    return prefs.setString(key, value);
  }

  static String? _loadLegacy() {
    final loader = _legacyLoaderOverride;
    if (loader != null) return loader();
    return legacy_io.loadLegacySave();
  }

  static void _attemptMarkLegacy(int seq) {
    if (!_legacyMarkerPending) return;
    var marked = false;
    try {
      final marker = _legacyMarkerOverride;
      marked = marker != null ? marker() : legacy_io.markLegacySaveMigrated();
    } catch (e, st) {
      debugPrint('[SaveStore] Legacy migration marker threw: $e\n$st');
      marked = false;
    }
    if (marked) {
      _legacyMarkerPending = false;
      if (legacyMigrationResult == LegacyMigrationResult.markerFailed) {
        legacyMigrationResult = LegacyMigrationResult.success;
      }
      if (lastError == _legacyMarkerWarning && seq >= _errorSeq) {
        _errorSeq = 0;
        lastError = null;
      }
      return;
    }
    debugPrint('[SaveStore] $_legacyMarkerWarning');
    legacyMigrationResult = LegacyMigrationResult.markerFailed;
    if (seq >= _errorSeq) {
      _errorSeq = seq;
      lastError = _legacyMarkerWarning;
    }
  }

  /// Test hooks for deterministic failure/ordering and migration behavior.
  ///
  /// By default the legacy desktop loader is isolated (`() => null`) so tests
  /// never read or mark a developer's local `shadow_gates_save.json`. Pass
  /// [legacyLoader] explicitly to exercise migration.
  @visibleForTesting
  static void configureForTesting({
    SaveStoreReader? reader,
    SaveStoreWriter? writer,
    LegacySaveLoader? legacyLoader,
    LegacySaveMarker? legacyMarker,
    SaveLoadValidator? validator,
    List<Duration>? retryDelays,
  }) {
    _readerOverride = reader;
    _writerOverride = writer;
    _legacyLoaderOverride = legacyLoader ?? () => null;
    _legacyMarkerOverride = legacyMarker ?? () => true;
    _validatorOverride = validator;
    _retryDelaysOverride = retryDelays;
  }

  /// Clears cached state and test hooks (useful for tests).
  @visibleForTesting
  static void resetForTesting() {
    _retryTimer?.cancel();
    _retryTimer = null;
    for (final waiter in _waiters) {
      if (!waiter.completer.isCompleted) waiter.completer.complete(false);
    }
    _waiters.clear();
    _prefs = null;
    _persistedJson = null;
    _latestRequestedJson = null;
    _requestCounter = 0;
    _latestRequestSeq = 0;
    _persistedSeq = 0;
    _errorSeq = 0;
    _writeInFlight = false;
    _initialized = false;
    _legacyMarkerPending = false;
    _saveStatus = SaveStatus.idle;
    lastError = null;
    lastSavedAt = null;
    recoveryBackupSaved = false;
    legacyMigrationResult = LegacyMigrationResult.notNeeded;
    _readerOverride = null;
    _writerOverride = null;
    _legacyLoaderOverride = null;
    _legacyMarkerOverride = null;
    _validatorOverride = null;
    _retryDelaysOverride = null;
  }
}
