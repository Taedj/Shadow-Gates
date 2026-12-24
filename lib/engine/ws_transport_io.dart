import 'dart:convert';
import 'dart:io';

WebSocket? _socket;

bool isWsConnected() => _socket != null && _socket!.readyState == WebSocket.open;

Future<bool> connectWs(
  String url, {
  required void Function(Map<String, dynamic>) onMessage,
  required void Function(bool connected, String? assignedId) onStatus,
}) async {
  try {
    await _socket?.close();
    final ws = await WebSocket.connect(url).timeout(const Duration(seconds: 3));
    _socket = ws;
    onStatus(true, null);

    ws.listen(
      (raw) {
        if (raw is! String) return;
        try {
          final data = jsonDecode(raw) as Map<String, dynamic>;
          if (data['event'] == 'welcome') {
            onStatus(true, data['playerId'] as String?);
          } else {
            onMessage(data);
          }
        } catch (_) {}
      },
      onDone: () {
        _socket = null;
        onStatus(false, null);
      },
      onError: (_) {
        _socket = null;
        onStatus(false, null);
      },
    );
    return true;
  } catch (_) {
    _socket = null;
    onStatus(false, null);
    return false;
  }
}

void sendWsJson(Map<String, dynamic> data) {
  final ws = _socket;
  if (ws != null && ws.readyState == WebSocket.open) {
    try {
      ws.add(jsonEncode(data));
    } catch (_) {}
  }
}

Future<void> disconnectWs(
  void Function(bool connected, String? assignedId) onStatus,
) async {
  await _socket?.close();
  _socket = null;
  onStatus(false, null);
}
