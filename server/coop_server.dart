import 'dart:convert';
import 'dart:io';

/// Co-op WebSocket relay server for Shadow Gates (Milestone 1 hardened).
///
/// NOTE: This server is still a client-relayed prototype. Do NOT expose it
/// directly to the public internet without TLS (`wss://`), authentication,
/// and authoritative server-side combat validation (see MILESTONE_1_P0_REPORT.md).
///
/// Supports:
/// - Party Rooms (`join_room`) with automatic empty-room cleanup
/// - Bounded Shared Boss HP sync (`boss_damage` / `boss_state`)
/// - Global Abyss Tower Leaderboard (`POST /leaderboard`, `GET /leaderboard`)
/// Run locally with: `dart run server/coop_server.dart`
Future<void> main() async {
  const port = 8080;
  const maxMessageBytes = 4096;
  const maxBodyBytes = 1024;
  const maxMsgsPerSecond = 60;
  const maxBossDamagePerPacket = 500.0;
  const maxLeaderboardFloor = 10000;
  const defaultRoom = 'global_gate';
  const allowedRelayTypes = <String>{'move', 'skill', 'arise'};

  final roomPattern = RegExp(r'^[a-zA-Z0-9_-]{1,32}$');
  final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
  final clients = <String, _ClientSession>{};
  final roomBossHp = <String, double>{};
  final leaderboardFile = File('server/leaderboard.json');
  final leaderboard = <Map<String, dynamic>>[];

  if (leaderboardFile.existsSync()) {
    try {
      final raw = jsonDecode(leaderboardFile.readAsStringSync()) as List<dynamic>;
      leaderboard.addAll(raw.whereType<Map<String, dynamic>>());
    } catch (e) {
      stderr.writeln('[!] Failed to load leaderboard.json: $e');
    }
  }
  var nextId = 1;

  stdout.writeln('[ShadowGates Co-op] Listening on ws://0.0.0.0:$port/ws');

  void cleanupClient(_ClientSession session) {
    if (clients.remove(session.id) == null) return;
    final room = session.room;
    _broadcastRoom(
      clients,
      room: room,
      excludeId: session.id,
      payload: jsonEncode({'event': 'peer_left', 'playerId': session.id}),
    );
    final hasRemaining = clients.values.any((c) => c.room == room);
    if (!hasRemaining && room != defaultRoom) {
      roomBossHp.remove(room);
    }
    stdout.writeln('[-] ${session.id} disconnected (online: ${clients.length})');
  }

  await for (final request in server) {
    if (request.uri.path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      final socket = await WebSocketTransformer.upgrade(request);
      socket.pingInterval = const Duration(seconds: 25);
      final playerId = 'hunter_${nextId++}';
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
          if (raw is! String || raw.length > maxMessageBytes) return;

          // Simple per-client 1-second sliding window rate limit
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          if (nowMs - session.windowStartMs >= 1000) {
            session.windowStartMs = nowMs;
            session.windowCount = 0;
          }
          session.windowCount++;
          if (session.windowCount > maxMsgsPerSecond) return;

          try {
            final decoded = jsonDecode(raw);
            if (decoded is! Map<String, dynamic>) return;
            final event = decoded['event'] as String?;

            if (event == 'join_room') {
              final requested = (decoded['room'] as String?)?.trim() ?? defaultRoom;
              final nextRoom = roomPattern.hasMatch(requested) ? requested : defaultRoom;
              final oldRoom = session.room;
              if (oldRoom == nextRoom) return;
              session.room = nextRoom;
              roomBossHp.putIfAbsent(nextRoom, () => 1000.0);
              _broadcastRoom(
                clients,
                room: oldRoom,
                excludeId: playerId,
                payload: jsonEncode({'event': 'peer_left', 'playerId': playerId}),
              );
              if (!clients.values.any((c) => c.room == oldRoom) && oldRoom != defaultRoom) {
                roomBossHp.remove(oldRoom);
              }
              socket.add(jsonEncode({
                'event': 'room_joined',
                'room': nextRoom,
                'bossHp': roomBossHp[nextRoom],
              }));
              return;
            }

            if (event == 'boss_damage') {
              final rawDmg = (decoded['amount'] as num?)?.toDouble();
              if (rawDmg == null || rawDmg.isNaN || rawDmg.isInfinite || rawDmg <= 0) {
                return;
              }
              final dmg = rawDmg.clamp(0.0, maxBossDamagePerPacket);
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

            final cmdType = decoded['type'] as String?;
            if (cmdType == null || !allowedRelayTypes.contains(cmdType)) {
              return;
            }
            // Server stamps authoritative playerId (prevents spoofing).
            final safeMsg = <String, dynamic>{
              'type': cmdType,
              'playerId': playerId,
              if (decoded['dx'] is num) 'dx': (decoded['dx'] as num).toDouble().clamp(-1.0, 1.0),
              if (decoded['dy'] is num) 'dy': (decoded['dy'] as num).toDouble().clamp(-1.0, 1.0),
              if (decoded['skill'] is String) 'skill': decoded['skill'] as String,
            };
            _broadcastRoom(
              clients,
              room: session.room,
              excludeId: playerId,
              payload: jsonEncode(safeMsg),
            );
          } catch (e) {
            stderr.writeln('[!] Ignored malformed packet from $playerId: $e');
          }
        },
        onDone: () => cleanupClient(session),
        onError: (_) => cleanupClient(session),
      );
    } else if (request.uri.path == '/leaderboard') {
      request.response.headers.contentType = ContentType.json;
      if (request.method == 'POST') {
        try {
          if (request.contentLength > maxBodyBytes) {
            request.response
              ..statusCode = HttpStatus.requestEntityTooLarge
              ..write(jsonEncode({'error': 'payload_too_large'}))
              ..close();
            continue;
          }
          final body = await utf8.decoder.bind(request).join();
          if (body.length > maxBodyBytes) {
            request.response
              ..statusCode = HttpStatus.requestEntityTooLarge
              ..write(jsonEncode({'error': 'payload_too_large'}))
              ..close();
            continue;
          }
          final decoded = jsonDecode(body);
          if (decoded is Map<String, dynamic>) {
            final rawName = (decoded['name'] as String?)?.trim() ?? 'Hunter';
            final name = rawName.isEmpty
                ? 'Hunter'
                : (rawName.length > 24 ? rawName.substring(0, 24) : rawName);
            final floor = ((decoded['bestFloor'] as num?)?.toInt() ?? 0)
                .clamp(0, maxLeaderboardFloor);
            leaderboard.removeWhere((e) => e['name'] == name);
            leaderboard.add({'name': name, 'bestFloor': floor});
            leaderboard.sort(
              (a, b) => (b['bestFloor'] as int).compareTo(a['bestFloor'] as int),
            );
            if (leaderboard.length > 50) leaderboard.removeRange(50, leaderboard.length);
            leaderboardFile.parent.createSync(recursive: true);
            leaderboardFile.writeAsStringSync(jsonEncode(leaderboard));
          }
        } catch (e) {
          stderr.writeln('[!] Invalid leaderboard POST: $e');
        }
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
  int windowStartMs = 0;
  int windowCount = 0;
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
