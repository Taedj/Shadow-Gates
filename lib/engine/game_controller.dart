import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../core/camera/camera2d.dart';
import '../core/models/commands.dart';
import '../core/models/enums.dart';
import '../core/models/world.dart';
import '../core/models/world_map_patch.dart';
import '../core/systems/dungeon_generator.dart';
import '../core/systems/simulation.dart';
import 'save_store.dart';
import 'sfx_service.dart';
import 'world_map_sync.dart';
import 'ws_transport.dart';

typedef CameraSnapshot = ({
  double x,
  double y,
  double zoom,
  double baseScale,
  double? viewportWidth,
  double? viewportHeight,
});

/// Bridges Flutter's Ticker & input to the pure-Dart GameSimulation via GameTransport.
class GameController extends ChangeNotifier {
  GameController({GameSimulation? simulation, this.worldSync})
    : sim = simulation ?? GameSimulation(),
      sessionWorld = worldSync?.latest {
    GameSimulation.onSfx = SfxService.play;
    final local = LocalLoopbackTransport(sim);
    coop = CoopTransport(
      local: local,
      onRemoteMessage: (msg) {
        final ev = msg['event'] as String?;
        if (ev == 'boss_state' || ev == 'room_joined') {
          if (msg['room'] is String) coopRoom = msg['room'] as String;
          if (msg['bossHp'] is num) {
            sharedBossHp = (msg['bossHp'] as num).toDouble();
          }
          notifyListeners();
          return;
        }
        sim.applyRemoteEvent(msg);
        frameTick.value++;
      },
      onStatusChanged: (connected, id) {
        coopConnected = connected;
        coopPlayerId = id;
        notifyListeners();
      },
    );
    sim.onBossDamaged = (amount) {
      if (coopConnected) {
        coop.sendRaw({'event': 'boss_damage', 'amount': amount});
      }
    };
    transport = coop;
    if (sessionWorld != null) sim.applyMapPatch(sessionWorld);
    _lastSavedVersion = sim.saveVersion;
    _lastRequestedSaveVersion = _lastSavedVersion;
    final saved = SaveStore.load();
    if (saved != null) {
      if (!sim.importSaveJson(saved)) {
        _saveBlocked = true;
        corruptSaveRaw = saved;
        saveLoadError =
            sim.lastImportError ?? 'Saved game data could not be imported.';
        debugPrint(
          '[GameController] $saveLoadError Original save preserved; auto-save blocked.',
        );
      }
    }
    SfxService.enabled = sim.sfxEnabled;
    _syncCameraBounds();
  }

  final GameSimulation sim;
  final WorldMapSync? worldSync;
  final WorldMapPatch? sessionWorld;
  int? _previewRevision;
  int? get previewRevision => _previewRevision;
  final _camera = Camera2D(followStrength: 10, lookAhead: 0.08);
  DungeonLayout? _cameraArena;
  bool _cameraBoundsInitialized = false;

  String? _cameraMapId;

  /// Camera state in world coordinates and logical viewport dimensions.
  CameraSnapshot get cameraSnapshot => (
    x: _camera.positionX,
    y: _camera.positionY,
    zoom: _camera.zoom,
    baseScale: _camera.projectionScale,
    viewportWidth: _camera.viewportWidth,
    viewportHeight: _camera.viewportHeight,
  );

  /// Applies the canvas layout without notifying widgets during layout.
  void updateViewport(double width, double height, double scale) {
    if (!width.isFinite ||
        width <= 0 ||
        !height.isFinite ||
        height <= 0 ||
        !scale.isFinite ||
        scale <= 0) {
      return;
    }
    if (width == _camera.viewportWidth &&
        height == _camera.viewportHeight &&
        scale == _camera.projectionScale) {
      return;
    }

    final x = _camera.positionX;
    final y = _camera.positionY;
    _camera.setProjectionScale(scale);
    _camera.setViewport(width, height);
    // Clamp the original position against the final layout dimensions.
    _camera.snapTo(x, y);
  }

  bool _syncCameraBounds() {
    final arena = sim.usesSceneMap ? null : sim.layout;
    final map = arena == null ? sim.sceneMap : null;
    if (_cameraBoundsInitialized &&
        identical(_cameraArena, arena) &&
        _cameraMapId == map?.id) {
      return false;
    }

    _cameraBoundsInitialized = true;
    _cameraArena = arena;
    _cameraMapId = map?.id;
    final RegionBounds bounds;
    if (arena != null) {
      bounds = RegionBounds(
        minX: -arena.halfWidth,
        minY: -arena.halfHeight,
        maxX: arena.halfWidth,
        maxY: arena.halfHeight,
      );
    } else {
      bounds = map!.bounds;
    }
    _camera.setBounds(
      minX: bounds.minX,
      minY: bounds.minY,
      maxX: bounds.maxX,
      maxY: bounds.maxY,
    );
    _camera.snapTo(sim.playerX, sim.playerY);
    return true;
  }

  late final CoopTransport coop;
  late final GameTransport transport;
  bool coopConnected = false;
  String? coopPlayerId;
  String coopRoom = 'global_gate';
  double? sharedBossHp;
  int _lastSavedVersion = 0;
  int _lastRequestedSaveVersion = 0;
  bool _saveBlocked = false;

  /// Non-null when the persisted save existed but failed validation/import.
  String? saveLoadError;

  /// Exact persisted JSON that failed to import, kept read-only for recovery
  /// backup/export until the player explicitly starts a new game.
  String? corruptSaveRaw;

  /// True when import failed; auto-save is suppressed so the original corrupt
  /// save is never silently overwritten by a fresh simulation.
  bool get isSaveBlocked => _saveBlocked;

  /// Simulation version most recently confirmed persisted by SaveStore.
  @visibleForTesting
  int get lastSavedSimVersion => _lastSavedVersion;

  void joinCoopRoom(String room) {
    coopRoom = room;
    if (coopConnected) {
      coop.joinRoom(room);
    }
    notifyListeners();
  }

  Future<bool> toggleCoop() async {
    if (coopConnected) {
      await coop.disconnect();
      return false;
    }
    return coop.connect('ws://127.0.0.1:8080/ws');
  }

  Ticker? _ticker;
  Duration _lastElapsed = Duration.zero;
  int _uiThrottleCounter = 0;

  // Exposed repaint signal for the Canvas at full 60fps without rebuilding all HUD widgets
  final ValueNotifier<int> frameTick = ValueNotifier<int>(0);

  void attachTicker(TickerProvider vsync) {
    _ticker?.dispose();
    _lastElapsed = Duration.zero;
    _ticker = vsync.createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : (elapsed - _lastElapsed).inMicroseconds / 1000000.0;
    _lastElapsed = elapsed;

    final hadShake = sim.shakeIntensity > 0;
    final previousSkillState = sim.skillStateVersion;
    sim.tick(dt);
    _autoSaveIfNeeded();
    final changedScene = _syncCameraBounds();
    if (!sim.paused) {
      _camera.setTarget(
        sim.playerX,
        sim.playerY,
        vx: sim.playerVx,
        vy: sim.playerVy,
      );
      _camera.update(dt.clamp(0.0, 0.05));
    }
    if (!sim.paused || hadShake || changedScene) {
      frameTick.value++;
    }

    // Refresh Flutter HUD overlays smoothly ~15Hz
    _uiThrottleCounter++;
    if (_uiThrottleCounter >= 4 || previousSkillState != sim.skillStateVersion) {
      _uiThrottleCounter = 0;
      notifyListeners();
    }
  }

  void toggleAutoBattle() {
    sim.toggleAutoBattle();
    _autoSaveIfNeeded();
    notifyListeners();
  }

  void send(GameCommand command) {
    final isTravel = command.type == CommandType.travelDoor ||
        command.type == CommandType.takeGuide ||
        (command.type == CommandType.enterGate && sim.inMappedGate);
    final before = isTravel ? (sim.playerX, sim.playerY) : null;
    transport.send(command);
    if (command.type == CommandType.move) {
      // Flush any pending auto-save without rebuilding the entire HUD widget
      // tree (which would interrupt simultaneous skill-button presses).
      _autoSaveIfNeeded();
      return;
    }
    _syncCameraBounds();
    if (before != null && before != (sim.playerX, sim.playerY)) {
      _camera.snapTo(sim.playerX, sim.playerY);
    }
    _autoSaveIfNeeded();
    notifyListeners();
    frameTick.value++;
  }

  void applyMapPatch(WorldMapPatch? patch) {
    if (sim.phase != GamePhase.hub) return;
    _previewRevision = patch?.revision;
    sim.applyMapPatch(patch ?? sessionWorld);
    _cameraBoundsInitialized = false;
    _syncCameraBounds();
    frameTick.value++;
    notifyListeners();
  }

  void _autoSaveIfNeeded() {
    if (_saveBlocked) return;
    if (sim.saveVersion == _lastSavedVersion ||
        sim.saveVersion == _lastRequestedSaveVersion) {
      return;
    }
    final version = sim.saveVersion;
    _lastRequestedSaveVersion = version;
    final json = sim.exportSaveJson();
    final future = SaveStore.save(json);
    future.then(
      (ok) {
        if (ok && version > _lastSavedVersion) {
          _lastSavedVersion = version;
        }
      },
      onError: (Object error, StackTrace stack) {
        debugPrint('[GameController] Save future error: $error\n$stack');
      },
    );
  }

  /// Explicit recovery hook for a pending/failed save without waiting for a
  /// newer simulation state change. Updates the saved version only on success.
  Future<bool> retryPendingSave() async {
    if (_saveBlocked) return false;
    final ok = await SaveStore.retryPending();
    if (ok) {
      if (_lastRequestedSaveVersion > _lastSavedVersion) {
        _lastSavedVersion = _lastRequestedSaveVersion;
      }
    }
    notifyListeners();
    return ok;
  }

  /// Re-reads the active save slot and retries importing it. On failure the
  /// corrupt original stays untouched and auto-save remains blocked.
  Future<bool> retryLoadSave() async {
    if (!_saveBlocked) return true;
    final String? raw;
    try {
      raw = await SaveStore.reloadPersisted();
    } catch (e, st) {
      debugPrint('[GameController] retryLoadSave failed: $e\n$st');
      saveLoadError = 'Retry load failed: $e';
      notifyListeners();
      return false;
    }
    if (raw == null || raw.isEmpty) {
      corruptSaveRaw = null;
      saveLoadError = null;
      notifyListeners();
      return false;
    }
    corruptSaveRaw = raw;
    final versionBeforeImport = sim.saveVersion;
    if (!sim.importSaveJson(raw)) {
      saveLoadError =
          sim.lastImportError ?? 'Saved game data still could not be imported.';
      notifyListeners();
      return false;
    }
    _saveBlocked = false;
    saveLoadError = null;
    corruptSaveRaw = null;
    // A stale dungeon refund is a new change even after save recovery.
    _lastSavedVersion = versionBeforeImport;
    _lastRequestedSaveVersion = versionBeforeImport;
    _syncCameraBounds();
    SfxService.enabled = sim.sfxEnabled;
    notifyListeners();
    return true;
  }

  /// Writes the unreadable raw save into a separate recovery slot without
  /// touching the active save key.
  Future<bool> preserveCorruptSaveBackup() async {
    final raw = corruptSaveRaw;
    if (raw == null) return false;
    final ok = await SaveStore.preserveRecoveryBackup(raw);
    notifyListeners();
    return ok;
  }

  /// Explicitly starts a fresh game after corrupt-save recovery. The original
  /// raw save is preserved in the recovery slot first; if that backup fails,
  /// the active save is left untouched and auto-save stays blocked.
  Future<bool> startNewGameAfterCorruptSave() async {
    if (!_saveBlocked) return false;
    final raw = corruptSaveRaw;
    if (raw != null) {
      final backedUp = await SaveStore.preserveRecoveryBackup(raw);
      if (!backedUp) {
        notifyListeners();
        return false;
      }
    }
    sim.resetProgress();
    _saveBlocked = false;
    saveLoadError = null;
    corruptSaveRaw = null;
    _lastSavedVersion = -1;
    _lastRequestedSaveVersion = sim.saveVersion;
    notifyListeners();

    final version = sim.saveVersion;
    final ok = await SaveStore.save(sim.exportSaveJson());
    if (ok) {
      _lastSavedVersion = version;
    }
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _ticker?.dispose();
    frameTick.dispose();
    super.dispose();
  }
}
