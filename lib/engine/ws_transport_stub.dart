bool isWsConnected() => false;

Future<bool> connectWs(
  String url, {
  required void Function(Map<String, dynamic>) onMessage,
  required void Function(bool connected, String? assignedId) onStatus,
}) async {
  onStatus(false, null);
  return false;
}

void sendWsJson(Map<String, dynamic> data) {}

Future<void> disconnectWs(
  void Function(bool connected, String? assignedId) onStatus,
) async {
  onStatus(false, null);
}
