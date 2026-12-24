import 'dart:convert';
import 'dart:io';

/// Authoritative-ready Co-op WebSocket server for Shadow Gates.
/// Supports:
/// - Party Rooms (`join_room`)
/// - Shared Boss HP sync (`boss_damage` / `boss_state`)
/// - Global Abyss Tower Leaderboard (`POST /leaderboard`, `GET /leaderboard`)
/// Run locally with: `dart run server/coop_server.dart`
Future<void> main() async {
  const port = 8080;
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  final clients = <String, _ClientSession>{};
  final roomBossHp = <String, double>{};
  final leaderboardFile = File('server/leaderboard.json');
  final leaderboard = <Map<String, dynamic>>[];
  if (leaderboardFile.existsSync()) {
    try {
      final raw = jsonDecode(leaderboardFile.readAsStringSync()) as List<dynamic>;
      leaderboard.addAll(raw.whereType<Map<String, dynamic>>());
    } catch (_) {}
  }
  var nextId = 1;

  stdout.writeln('[ShadowGates Co-op] Listening on ws://0.0.0.0:$port/ws');

  await for (final request in server) {
    if (request.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      final socket = await WebSocketTransformer.upgrade(request);
      final playerId = 'hunter_${nextId++}';
      const defaultRoom = 'global_gate';
      final session = _ClientSession(playerId, defaultRoom, socket);
      clients[playerId] = session;
      roomBossHp.putIfAbsent(defaultRoom, () => 1000.0);

      socket.add(jsonEncode({
        'event': 'welcome',
        'playerId': playerId,
        'room': defaultRoom,
        'bossHp': roomBossHp[defaultRoom],
        'peers': clients.values
            .where((c) => c.id != playerId && c.room == defaultRoom)
            .map((c) => c.id)
            .toList(),
      }));

      _broadcastRoom(
        clients,
        room: defaultRoom,
        excludeId: playerId,
        payload: jsonEncode({'event': 'peer_joined', 'playerId': playerId}),
      );
      stdout.writeln('[+] $playerId joined $defaultRoom (online: ${clients.length})');

      socket.listen(
        (raw) {
          if (raw is! String) return;
          try {
            final msg = jsonDecode(raw) as Map<String, dynamic>;
            final event = msg['event'] as String?;

            if (event == 'join_room') {
              final nextRoom = (msg['room'] as String?) ?? defaultRoom;
              final oldRoom = session.room;
              session.room = nextRoom;
              roomBossHp.putIfAbsent(nextRoom, () => 1000.0);
              _broadcastRoom(
                clients,
                room: oldRoom,
                excludeId: playerId,
                payload: jsonEncode({'event': 'peer_left', 'playerId': playerId}),
              );
              socket.add(jsonEncode({
                'event': 'room_joined',
                'room': nextRoom,
                'bossHp': roomBossHp[nextRoom],
              }));
              return;
            }

            if (event == 'boss_damage') {
              final dmg = (msg['amount'] as num?)?.toDouble() ?? 0;
              final hp = ((roomBossHp[session.room] ?? 1000.0) - dmg).clamp(0.0, 999999.0);
              roomBossHp[session.room] = hp;
              final payload = jsonEncode({
                'event': 'boss_state',
                'room': session.room,
                'bossHp': hp,
              });
              _broadcastRoom(clients, room: session.room, excludeId: '', payload: payload);
              return;
            }

            msg['playerId'] = playerId;
            _broadcastRoom(
              clients,
              room: session.room,
              excludeId: playerId,
              payload: jsonEncode(msg),
            );
          } catch (_) {}
        },
        onDone: () {
          clients.remove(playerId);
          _broadcastRoom(
            clients,
            room: session.room,
            excludeId: playerId,
            payload: jsonEncode({'event': 'peer_left', 'playerId': playerId}),
          );
          stdout.writeln('[-] $playerId disconnected (online: ${clients.length})');
        },
      );
    } else if (request.uri.path == '/leaderboard') {
      request.response.headers.contentType = ContentType.json;
      if (request.method == 'POST') {
        try {
          final body = await utf8.decoder.bind(request).join();
          final entry = jsonDecode(body) as Map<String, dynamic>;
          final name = (entry['name'] as String?) ?? 'Hunter';
          final floor = (entry['bestFloor'] as num?)?.toInt() ?? 0;
          leaderboard.removeWhere((e) => e['name'] == name);
          leaderboard.add({'name': name, 'bestFloor': floor});
          leaderboard.sort((a, b) => (b['bestFloor'] as int).compareTo(a['bestFloor'] as int));
          if (leaderboard.length > 50) leaderboard.removeRange(50, leaderboard.length);
          leaderboardFile.parent.createSync(recursive: true);
          leaderboardFile.writeAsStringSync(jsonEncode(leaderboard));
        } catch (_) {}
      }
      request.response
        ..statusCode = HttpStatus.ok
        ..write(jsonEncode({'leaderboard': leaderboard}))
        ..close();
    } else {
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'service': 'shadow_gates_coop',
          'online': clients.length,
          'rooms': roomBossHp.length,
        }))
        ..close();
    }
  }
}

class _ClientSession {
  _ClientSession(this.id, this.room, this.socket);
  final String id;
  String room;
  final WebSocket socket;
}

void _broadcastRoom(
  Map<String, _ClientSession> clients, {
  required String room,
  required String excludeId,
  required String payload,
}) {
  for (final session in clients.values) {
    if (session.room != room || session.id == excludeId) continue;
    try {
      session.socket.add(payload);
    } catch (_) {}
  }
}
