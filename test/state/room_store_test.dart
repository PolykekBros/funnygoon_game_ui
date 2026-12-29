@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/state/room_store.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';
import 'package:funnygoon_game_ui/ws/ws_client.dart';

void main() {
  late HttpServer server;
  final sockets = <WebSocket>[];
  final received = <Map<String, dynamic>>[];
  var snapshot = <String, dynamic>{
    'type': 'state',
    'role': 'player',
    'view': {'status': 'lobby', 'scores': <Object>[]},
  };

  setUp(() async {
    received.clear();
    snapshot = {
      'type': 'state',
      'role': 'player',
      'view': {'status': 'lobby', 'scores': <Object>[]},
    };
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.add(jsonEncode(snapshot));
      socket.listen((raw) {
        if (raw is String) {
          received.add(jsonDecode(raw) as Map<String, dynamic>);
        }
      }, onDone: () => sockets.remove(socket));
    });
  });

  tearDown(() async {
    for (final socket in List.of(sockets)) {
      await socket.close();
    }
    sockets.clear();
    await server.close(force: true);
  });

  void broadcast(Map<String, dynamic> message) {
    for (final socket in sockets) {
      socket.add(jsonEncode(message));
    }
  }

  Future<RoomStore> connectedStore() async {
    final client = WsClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      roomCode: 'ABCD',
      role: WsRole.player,
      token: 'rt',
      playerId: 'p1',
    );
    final store = RoomStore(client);
    addTearDown(store.dispose);
    final snapshotArrived = client.messages.firstWhere((m) => m is StateMessage);
    store.connect();
    await snapshotArrived.timeout(const Duration(seconds: 5));
    // Let the store's own subscription process the same event.
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return store;
  }

  test('lobby snapshot fills scores and phase', () async {
    snapshot = {
      'type': 'state',
      'role': 'player',
      'view': {
        'status': 'lobby',
        'scores': [
          {'player_id': 'p1', 'name': 'Аня', 'emoji': '🎄', 'score': 0},
        ],
      },
    };
    final store = await connectedStore();
    expect(store.phase, RoomPhase.lobby);
    expect(store.scores.single.name, 'Аня');
    expect(store.view, isNull);
    expect(store.connection, WsConnectionStatus.connected);
  });

  test('running snapshot restores cached view (reconnect mid-round)',
      () async {
    snapshot = {
      'type': 'state',
      'role': 'player',
      'view': {
        'status': 'running',
        'round_index': 2,
        'total_rounds': 4,
        'module': 'funniest_answer',
        'scores': <Object>[],
        'view': {'type': 'text_input', 'prompt': 'Ответ?', 'max_length': 120},
      },
    };
    final store = await connectedStore();
    expect(store.phase, RoomPhase.running);
    expect(store.roundModule, 'funniest_answer');
    expect(store.roundIndex, 2);
    expect(store.totalRounds, 4);
    expect(store.view?['type'], 'text_input');
  });

  test('render replaces view and bumps viewSeq', () async {
    final store = await connectedStore();
    final seqBefore = store.viewSeq;
    broadcast({
      'type': 'render',
      'target': 'player',
      'view': {'type': 'button_grid', 'buttons': <Object>[]},
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.view?['type'], 'button_grid');
    expect(store.viewSeq, greaterThan(seqBefore));
  });

  test('round lifecycle: started → completed → finished', () async {
    final store = await connectedStore();
    broadcast({
      'type': 'round',
      'event': 'started',
      'module': 'betting',
      'index': 1,
      'total': 2,
    });
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.phase, RoomPhase.running);
    expect(store.roundModule, 'betting');

    broadcast({'type': 'timer', 'seconds': 30});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.timerSeconds, 30);

    broadcast({'type': 'round', 'event': 'completed'});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.phase, RoomPhase.running);
    expect(store.roundModule, isNull);
    expect(store.timerSeconds, isNull);

    broadcast({'type': 'round', 'event': 'finished'});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.phase, RoomPhase.finished);
  });

  test('scores and sound events update state', () async {
    final store = await connectedStore();
    broadcast({
      'type': 'scores',
      'scores': [
        {'player_id': 'p1', 'name': 'Аня', 'score': 500},
      ],
    });
    broadcast({'type': 'sound', 'name': 'win'});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.scores.single.score, 500);
    expect(store.pendingSound, 'win');
    expect(store.soundSeq, 1);
  });

  test('kick error sets kicked flag', () async {
    final store = await connectedStore();
    broadcast({'type': 'error', 'message': 'kicked by host'});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.kicked, isTrue);
    expect(store.lastError, 'kicked by host');
  });

  test('plain error does not kick and can be cleared', () async {
    final store = await connectedStore();
    broadcast({'type': 'error', 'message': 'round not active'});
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(store.kicked, isFalse);
    store.clearError();
    expect(store.lastError, isNull);
  });

  test('actions are forwarded to the server', () async {
    final store = await connectedStore();
    store.sendPlayerAction({'choice': 'truth'});
    store.sendHostAction('reveal');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(received, [
      {'type': 'player_action', 'payload': {'choice': 'truth'}},
      {'type': 'host_action', 'action': 'reveal', 'payload': <String, Object>{}},
    ]);
  });
}
