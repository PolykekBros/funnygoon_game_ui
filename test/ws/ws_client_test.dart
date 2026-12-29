@TestOn('vm')
library;


import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';
import 'package:funnygoon_game_ui/ws/ws_client.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'fake_ws_server.dart';

void main() {
  late FakeWsServer server;

  setUp(() async {
    server = FakeWsServer();
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  WsClient buildClient({
    WsRole role = WsRole.player,
    String? token = 'reconnect-token',
    String? playerId = 'p1',
    Duration pingInterval = const Duration(seconds: 20),
  }) => WsClient(
    baseUrl: server.baseUrl,
    roomCode: 'ABCD',
    role: role,
    token: token,
    playerId: playerId,
    pingInterval: pingInterval,
  );

  test('connects with role/token/player_id and receives snapshot', () async {
    final client = buildClient();
    addTearDown(client.close);
    final firstMessage = client.messages.first;
    client.connect();
    final message = await firstMessage.timeout(const Duration(seconds: 5));
    expect(message, isA<StateMessage>());
    expect(server.lastQuery, {
      'role': 'player',
      'token': 'reconnect-token',
      'player_id': 'p1',
    });
    expect(client.status, WsConnectionStatus.connected);
  });

  test('screen connects without credentials', () async {
    final client = buildClient(
      role: WsRole.screen,
      token: null,
      playerId: null,
    );
    addTearDown(client.close);
    final firstMessage = client.messages.first;
    client.connect();
    await firstMessage.timeout(const Duration(seconds: 5));
    expect(server.lastQuery, {'role': 'screen'});
  });

  test('sends player actions and host actions on the wire', () async {
    final client = buildClient();
    addTearDown(client.close);
    final connected = client.statusChanges
        .firstWhere((s) => s == WsConnectionStatus.connected);
    client.connect();
    await connected.timeout(const Duration(seconds: 5));

    client.send(const PlayerActionMessage({'text': 'ответ'}));
    client.send(const HostActionMessage('next'));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.received, [
      {'type': 'player_action', 'payload': {'text': 'ответ'}},
      {'type': 'host_action', 'action': 'next', 'payload': <String, Object>{}},
    ]);
  });

  test('heartbeat ping gets pong', () async {
    final client = buildClient(pingInterval: const Duration(milliseconds: 100));
    addTearDown(client.close);
    final pong = client.messages.where((m) => m is PongMessage).first;
    client.connect();
    await pong.timeout(const Duration(seconds: 5));
    expect(server.received.first, {'type': 'ping'});
  });

  test('reconnects after drop and rebuilds from fresh snapshot', () async {
    server.snapshot = {
      'type': 'state',
      'role': 'player',
      'view': {
        'status': 'running',
        'round_index': 1,
        'total_rounds': 2,
        'module': 'betting',
        'scores': <Object>[],
        'view': {'type': 'timer', 'seconds': 15},
      },
    };
    final client = buildClient();
    addTearDown(client.close);
    final states = <StateMessage>[];
    client.messages.listen((m) { if (m is StateMessage) states.add(m); });
    final reconnected = client.statusChanges
        .where((s) => s == WsConnectionStatus.reconnecting)
        .first;
    client.connect();
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(states, hasLength(1));

    await server.dropAll();
    await reconnected.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(server.connectCount, 2);
    expect(states, hasLength(2));
    expect(states.last.view['view'], {'type': 'timer', 'seconds': 15});
    expect(client.status, WsConnectionStatus.connected);
  });

  test('rejected upgrade stops retrying and closes', () async {
    server.rejectUpgrade = true;
    final client = buildClient();
    addTearDown(client.close);
    final closed = client.statusChanges
        .firstWhere((s) => s == WsConnectionStatus.closed);
    client.connect();
    await closed.timeout(const Duration(seconds: 5));
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(server.connectCount, 0);
    expect(client.status, WsConnectionStatus.closed);
  });

  test('uri maps http to ws and https to wss', () {
    WsClient client(String base) => WsClient(
      baseUrl: base,
      roomCode: 'ABCD',
      role: WsRole.host,
      token: 't',
      channelFactory: WebSocketChannel.connect,
    );
    expect(client('http://x:8090').uri.toString(),
        'ws://x:8090/ws/ABCD?role=host&token=t');
    expect(client('https://x').uri.toString(),
        'wss://x/ws/ABCD?role=host&token=t');
    expect(client('https://x/api').uri.toString(),
        'wss://x/api/ws/ABCD?role=host&token=t');
  });
}
