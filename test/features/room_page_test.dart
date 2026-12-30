@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/host/room_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';
import 'package:funnygoon_game_ui/ws/ws_client.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../ws/fake_ws_server.dart';
import 'audio_mock.dart';
import 'host_fixtures.dart';
import 'ws_test_helpers.dart';

/// Widget test that unmounts the tree and flushes real socket-close
/// timers afterwards, so fake-zone teardown timers never leak.
void wsTestWidgets(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    addTearDown(() => teardownRealIo(tester));
    await body(tester);
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;
  late FakeWsServer server;

  setUp(() async {
    mockAudioPlatform();
    store = await loggedInStore();
    await store.setReduceMotion(true);
    await store.setSoundEnabled(false);
    server = FakeWsServer();
    server.snapshot = lobbySnapshot(scores: [scoreJson()]);
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  WsClient hostClient(String code) => WsClient(
    baseUrl: server.baseUrl,
    roomCode: code,
    role: WsRole.host,
    token: 'tok',
    pingInterval: const Duration(hours: 1),
  );

  Widget wrap(ApiClient client) => MaterialApp(
    theme: AppTheme.build(),
    home: RoomPage(
      apiClient: client,
      store: store,
      gameId: 'g1',
      gameTitle: 'Новогодняя вечеринка',
      clientFactory: hostClient,
    ),
  );

  ApiClient restClient(
    Future<dynamic> Function(String method, String path, String? body) handle,
  ) => ApiClient(
    baseUrl: 'http://x',
    httpClient: MockClient((request) async {
      final result = await handle(
        request.method,
        request.url.path,
        request.body.isEmpty ? null : request.body,
      );
      if (result is Map && result['status'] == 204) {
        return jsonResponse({}, status: 204);
      }
      return jsonResponse(result);
    }),
  );

  ApiClient lobbyClient() => restClient((method, path, body) async {
    if (method == 'POST' && path == '/api/sessions') {
      expect(jsonDecode(body!), {'game_id': 'g1'});
      return {'session': sessionJson(), 'room_code': 'ABCD'};
    }
    fail('unexpected $method $path');
  });

  Future<void> pumpConnected(WidgetTester tester, ApiClient client) async {
    await tester.pumpWidget(wrap(client));
    await pumpRealIo(tester);
  }

  wsTestWidgets('opens room, connects with host token, shows code and roster', (
    tester,
  ) async {
    server.snapshot = lobbySnapshot(
      scores: [
        scoreJson(),
        scoreJson(id: 'p2', name: 'Борис', emoji: '🐻', score: 300),
        scoreJson(id: 'p3', name: 'Ушёл', isActive: false),
      ],
    );
    await pumpConnected(tester, lobbyClient());

    expect(server.lastQuery, {'role': 'host', 'token': 'tok'});
    expect(find.text('ABCD'), findsOneWidget);
    expect(find.text('Лобби — ждём игроков'), findsOneWidget);
    expect(find.text('Игроки (2/12)'), findsOneWidget);
    expect(find.text('Аня'), findsOneWidget);
    expect(find.text('Борис'), findsOneWidget);
    expect(find.text('Ушёл'), findsNothing);
    expect(find.text('300'), findsOneWidget);
    expect(find.text('Начать игру'), findsOneWidget);
    // QR join link points at the SPA with ?join=CODE.
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.semanticsLabel, contains('/?join=ABCD'));
  });

  wsTestWidgets('start switches to running and offers finish', (tester) async {
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      if (method == 'POST' && path == '/api/sessions/ABCD/start') {
        return sessionJson(status: 'running');
      }
      fail('unexpected $method $path');
    });
    await pumpConnected(tester, client);

    await tester.ensureVisible(find.text('Начать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Начать игру'));
    await tester.pump();
    server.broadcast({
      'type': 'round',
      'event': 'started',
      'module': 'funniest_answer',
      'index': 1,
      'total': 2,
    });
    await pumpRealIo(tester, ms: 100);

    expect(find.text('Игра идёт'), findsOneWidget);
    expect(find.text('Завершить игру'), findsOneWidget);
    expect(find.text('Начать игру'), findsNothing);
    expect(find.text('Раунд 1 из 2'), findsOneWidget);
    expect(find.text('Предыдущий раунд'), findsNothing);
    server.broadcast({
      'type': 'round',
      'event': 'started',
      'module': 'betting',
      'index': 2,
      'total': 2,
    });
    await pumpRealIo(tester, ms: 100);
    final previous = find.text('Предыдущий раунд');
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await waitForIo(
      tester,
      () => server.received.any((m) => m['action'] == 'prev_round'),
    );
    expect(server.received.last, {
      'type': 'host_action',
      'action': 'prev_round',
      'payload': <String, dynamic>{},
    });
  });

  wsTestWidgets('host button ids are forwarded verbatim as host_action', (
    tester,
  ) async {
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      fail('unexpected $method $path');
    });
    server.snapshot = runningSnapshot(
      view: {
        'type': 'button_grid',
        'buttons': [
          {'id': 'show', 'label': 'Показать вопрос'},
          {'id': 'next', 'label': 'Следующий рассказчик'},
        ],
      },
    );
    await pumpConnected(tester, client);

    await tester.ensureVisible(find.text('Показать вопрос'));
    await tester.pump();
    await tester.tap(find.text('Показать вопрос'));
    await waitForIo(
      tester,
      () => server.received.any((m) => m['type'] == 'host_action'),
    );
    expect(server.received.last, {
      'type': 'host_action',
      'action': 'show',
      'payload': <String, dynamic>{},
    });
    // A host action can update only the TV or score without replacing the grid.
    await tester.tap(find.text('Показать вопрос'));
    final next = find.text('Следующий рассказчик');
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await waitForIo(
      tester,
      () => server.received.any((m) => m['action'] == 'next'),
    );
    expect(server.received.where((m) => m['action'] == 'show'), hasLength(2));
  });

  wsTestWidgets('host text_input submits resolve with text', (tester) async {
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      fail('unexpected $method $path');
    });
    server.snapshot = runningSnapshot(
      module: 'betting',
      view: {'type': 'text_input', 'prompt': 'Правильный ответ'},
    );
    await pumpConnected(tester, client);

    await tester.ensureVisible(find.byType(TextField));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'мандарин');
    await tester.tap(find.text('Отправить'));
    await waitForIo(
      tester,
      () => server.received.any((m) => m['type'] == 'host_action'),
    );
    expect(server.received.last, {
      'type': 'host_action',
      'action': 'resolve',
      'payload': {'text': 'мандарин'},
    });
  });

  wsTestWidgets('+100 sends delta and roster updates from scores message', (
    tester,
  ) async {
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      if (path == '/api/sessions/ABCD/players/p1/score') {
        expect(jsonDecode(body!), {'delta': 100});
        return {'ok': true, 'score': 100};
      }
      fail('unexpected $method $path');
    });
    await pumpConnected(tester, client);
    expect(find.text('0'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('+100'));
    await tester.pump();
    await tester.tap(find.byTooltip('+100'));
    await tester.pump();
    server.broadcast({
      'type': 'scores',
      'scores': [scoreJson(score: 100)],
    });
    await pumpRealIo(tester, ms: 100);
    expect(find.text('100'), findsOneWidget);
  });

  wsTestWidgets('kick asks confirmation then removes player', (tester) async {
    var kicked = false;
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      if (method == 'DELETE' && path == '/api/sessions/ABCD/players/p1') {
        kicked = true;
        return {'status': 204};
      }
      fail('unexpected $method $path');
    });
    await pumpConnected(tester, client);

    await tester.ensureVisible(find.byTooltip('Выгнать'));
    await tester.pump();
    await tester.tap(find.byTooltip('Выгнать'));
    await tester.pumpAndSettle();
    expect(find.text('Выгнать Аня?'), findsOneWidget);
    expect(kicked, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, 'Выгнать'));
    await tester.pump();
    expect(kicked, isTrue);
    server.broadcast({
      'type': 'scores',
      'scores': [scoreJson(isActive: false)],
    });
    await pumpRealIo(tester, ms: 100);
    expect(find.text('Аня'), findsNothing);
    expect(find.text('Игроки (0/12)'), findsOneWidget);
  });

  wsTestWidgets('round.completed switches finish label to show results', (
    tester,
  ) async {
    final client = restClient((method, path, body) async {
      if (method == 'POST' && path == '/api/sessions') {
        return {'session': sessionJson(), 'room_code': 'ABCD'};
      }
      fail('unexpected $method $path');
    });
    server.snapshot = runningSnapshot();
    await pumpConnected(tester, client);
    expect(find.text('Завершить игру'), findsOneWidget);

    server.broadcast({'type': 'round', 'event': 'completed'});
    await pumpRealIo(tester, ms: 100);
    expect(find.text('Завершить игру и показать итоги'), findsOneWidget);
    expect(find.text('Раунды закончились.'), findsOneWidget);
    expect(find.text('Повторить последний раунд'), findsOneWidget);
  });

  wsTestWidgets('room closed by host shows exit overlay', (tester) async {
    await pumpConnected(tester, lobbyClient());

    server.broadcast({'type': 'error', 'message': 'room closed by host'});
    await pumpRealIo(tester, ms: 100);
    expect(find.text('Комната закрыта.'), findsOneWidget);
    expect(find.text('На главную'), findsOneWidget);
  });

  wsTestWidgets('room creation failure shows friendly error', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient(
        (_) async => jsonResponse({
          'error': {'code': 'unauthorized', 'message': 'bad token'},
        }, status: 401),
      ),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();
    expect(find.text('Неверный токен. Войдите заново.'), findsOneWidget);
  });
}
