import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../core/models/commands.dart';
import '../core/systems/simulation.dart';
import 'save_store.dart';
import 'ws_transport.dart';

/// Bridges Flutter's Ticker & input to the pure-Dart GameSimulation via GameTransport.
class GameController extends ChangeNotifier {
  GameController({GameSimulation? simulation})
      : sim = simulation ?? GameSimulation() {
    final local = LocalLoopbackTransport(sim);
    coop = CoopTransport(
      local: local,
      onRemoteMessage: (msg) {
        final ev = msg['event'] as String?;
        if (ev == 'boss_state' || ev == 'room_joined') {
          if (msg['room'] is String) coopRoom = msg['room'] as String;
          if (msg['bossHp'] is num) sharedBossHp = (msg['bossHp'] as num).toDouble();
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
    final saved = SaveStore.load();
    if (saved != null) {
      sim.importSaveJson(saved);
    }
    _lastSavedVersion = sim.saveVersion;
  }

  final GameSimulation sim;
  late final CoopTransport coop;
  late final GameTransport transport;
  bool coopConnected = false;
  String? coopPlayerId;
  String coopRoom = 'global_gate';
  double? sharedBossHp;
  int _lastSavedVersion = 0;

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

    sim.tick(dt);
    _autoSaveIfNeeded();
    frameTick.value++;

    // Refresh Flutter HUD overlays smoothly ~15Hz
    _uiThrottleCounter++;
    if (_uiThrottleCounter >= 4) {
      _uiThrottleCounter = 0;
      notifyListeners();
    }
  }

  void send(GameCommand command) {
    transport.send(command);
    _autoSaveIfNeeded();
    notifyListeners();
    frameTick.value++;
  }

  void _autoSaveIfNeeded() {
    if (sim.saveVersion != _lastSavedVersion) {
      _lastSavedVersion = sim.saveVersion;
      SaveStore.save(sim.exportSaveJson());
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    frameTick.dispose();
    super.dispose();
  }
}
