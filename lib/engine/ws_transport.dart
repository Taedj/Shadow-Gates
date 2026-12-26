import '../core/models/commands.dart';
import 'ws_transport_stub.dart'
    if (dart.library.io) 'ws_transport_io.dart' as impl;

/// Cross-platform Co-op WebSocket transport wrapper.
/// Wraps a local [GameTransport] for instant response while syncing with peers.
class CoopTransport implements GameTransport {
  CoopTransport({
    required this.local,
    required this.onRemoteMessage,
    required this.onStatusChanged,
  });

  final GameTransport local;
  final void Function(Map<String, dynamic> message) onRemoteMessage;
  final void Function(bool connected, String? assignedId) onStatusChanged;

  bool get isConnected => impl.isWsConnected();

  Future<bool> connect(String url) => impl.connectWs(
        url,
        onMessage: onRemoteMessage,
        onStatus: onStatusChanged,
      );

  Future<void> disconnect() => impl.disconnectWs(onStatusChanged);

  void sendRaw(Map<String, dynamic> data) {
    if (isConnected) {
      impl.sendWsJson(data);
    }
  }

  void joinRoom(String room) {
    sendRaw({'event': 'join_room', 'room': room});
  }

  @override
  void send(GameCommand command) {
    local.send(command);
    if (isConnected && command.type != CommandType.travelDoor) {
      impl.sendWsJson(command.toJson());
    }
  }
}
