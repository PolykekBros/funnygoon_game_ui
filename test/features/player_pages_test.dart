@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/player/player_join_page.dart';
import 'package:funnygoon_game_ui/features/player/player_room_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';
import 'package:funnygoon_game_ui/ws/ws_client.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(await SharedPreferences.getInstance());
    await store.setReduceMotion(true);
    await store.setSoundEnabled(false);
    server = FakeWsServer();
    server.snapshot = lobbySnapshot(role: 'player', scores: [scoreJson()]);
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  WsClient playerClient() => WsClient(
    baseUrl: server.baseUrl,
    roomCode: 'ABCD',
    role: WsRole.player,
    token: 'rtok',
    playerId: 'p1',
    pingInterval: const Duration(hours: 1),
  );

  const identity = PlayerIdentity(
    roomCode: 'ABCD',
    playerId: 'p1',
    reconnectToken: 'rtok',
    name: 'Аня',
    emoji: '🦊',
  );

  Future<void> pumpConnected(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(), home: home));
    await pumpRealIo(tester);
  }

  Future<void> waitForReceived(WidgetTester tester, bool Function() done) =>
      waitForIo(tester, done);

  group('PlayerJoinPage', () {
    ApiClient joinClient({String preflightStatus = 'lobby'}) => ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({
            'session': sessionJson(status: preflightStatus),
            'players': [playerJson()],
          });
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/sessions/ABCD/join') {
          expect(jsonDecode(request.body), {'name': 'Аня', 'emoji': '🦊'});
          return jsonResponse({
            'player': playerJson(),
            'reconnect_token': 'rtok',
            'session_id': 's1',
          });
        }
        if (request.url.path == '/api/sessions/ZZZZ') {
          return jsonResponse({
            'error': {'code': 'not_found', 'message': 'no room'},
          }, status: 404);
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );

    wsTestWidgets('preflight shows lobby hint', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(),
          home: PlayerJoinPage(apiClient: joinClient(), store: store),
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'abcd');
      await tester.tap(find.text('Проверить комнату'));
      await tester.pumpAndSettle();
      expect(
        find.text('Комната найдена — лобби, можно входить 🎄'),
        findsOneWidget,
      );
    });

    wsTestWidgets('preflight of unknown room shows friendly error', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.build(),
          home: PlayerJoinPage(apiClient: joinClient(), store: store),
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'zzzz');
      await tester.tap(find.text('Проверить комнату'));
      await tester.pumpAndSettle();
      expect(
        find.text('Не найдено. Проверьте код комнаты или ссылку.'),
        findsOneWidget,
      );
    });

    wsTestWidgets('join persists identity and opens the controller', (
      tester,
    ) async {
      final client = joinClient();
      await pumpConnected(
        tester,
        PlayerJoinPage(
          apiClient: client,
          store: store,
          clientFactory: playerClient,
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'abcd');
      await tester.enterText(find.byType(TextField).at(1), 'Аня');
      await tester.ensureVisible(find.text('Войти'));
      await tester.pump();
      await tester.tap(find.text('Войти'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      // Controller connects to the fake server; flush real socket I/O.
      await pumpRealIo(tester);
      // Finish the route replacement transition so the join page unmounts.
      await tester.pumpAndSettle();

      final saved = store.playerIdentity;
      expect(saved, isNotNull);
      expect(saved!.roomCode, 'ABCD');
      expect(saved.playerId, 'p1');
      expect(saved.reconnectToken, 'rtok');
      // Controller page replaced the join page (offstage during the
      // replacement transition, hence skipOffstage: false).
      expect(find.byType(PlayerJoinPage, skipOffstage: false), findsNothing);
      expect(find.byType(PlayerRoomPage), findsOneWidget);
      expect(find.text('Аня'), findsOneWidget);
    });
  });

  group('PlayerRoomPage', () {
    wsTestWidgets('connects with reconnect identity and shows lobby wait', (
      tester,
    ) async {
      await pumpConnected(
        tester,
        PlayerRoomPage(
          apiClient: ApiClient(baseUrl: 'http://x'),
          store: store,
          identity: identity,
          clientFactory: playerClient,
        ),
      );
      expect(server.lastQuery, {
        'role': 'player',
        'token': 'rtok',
        'player_id': 'p1',
      });
      expect(
        find.text('Вы в комнате!\nЖдём, пока ведущий начнёт игру…'),
        findsOneWidget,
      );
      expect(find.text('Комната ABCD'), findsOneWidget);
    });

    wsTestWidgets('renders player view and forwards text as player_action', (
      tester,
    ) async {
      server.snapshot = runningSnapshot(
        role: 'player',
        view: {'type': 'text_input', 'prompt': 'Ваш смешной ответ'},
        scores: [
          scoreJson(score: 50),
          scoreJson(id: 'p2', name: 'Борис', emoji: '🐻', score: 80),
        ],
      );
      await pumpConnected(
        tester,
        PlayerRoomPage(
          apiClient: ApiClient(baseUrl: 'http://x'),
          store: store,
          identity: identity,
          clientFactory: playerClient,
        ),
      );
      expect(find.text('Ваш смешной ответ'), findsOneWidget);
      expect(find.text('Раунд 1 из 2'), findsOneWidget);
      expect(find.text('🦊'), findsOneWidget);
      expect(find.text('Счёт: 50'), findsOneWidget);
      expect(find.text('Борис'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      server.broadcast({
        'type': 'scores',
        'scores': [
          scoreJson(score: 75),
          scoreJson(id: 'p2', name: 'Борис', emoji: '🐻', score: 80),
        ],
      });
      await pumpRealIo(tester, ms: 100);
      expect(find.text('Счёт: 75'), findsOneWidget);
      expect(find.text('Ваш смешной ответ'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'олень в тапках');
      await tester.ensureVisible(find.text('Отправить'));
      await tester.tap(find.text('Отправить'));
      await waitForReceived(
        tester,
        () => server.received.any((m) => m['type'] == 'player_action'),
      );
      expect(server.received.last, {
        'type': 'player_action',
        'payload': {'text': 'олень в тапках'},
      });
      expect(find.text('Отправлено'), findsOneWidget);
    });

    wsTestWidgets('kick overlay exits and clears identity', (tester) async {
      await store.savePlayerIdentity(identity);
      await pumpConnected(
        tester,
        PlayerRoomPage(
          apiClient: ApiClient(baseUrl: 'http://x'),
          store: store,
          identity: identity,
          clientFactory: playerClient,
        ),
      );

      server.broadcast({'type': 'error', 'message': 'kicked by host'});
      await pumpRealIo(tester, ms: 100);
      expect(find.text('Вас выгнали из комнаты.'), findsOneWidget);

      await tester.tap(find.text('На главную'));
      await tester.pumpAndSettle();
      expect(store.playerIdentity, isNull);
      expect(find.byType(PlayerRoomPage), findsNothing);
    });

    wsTestWidgets('room closed overlay is shown', (tester) async {
      await pumpConnected(
        tester,
        PlayerRoomPage(
          apiClient: ApiClient(baseUrl: 'http://x'),
          store: store,
          identity: identity,
          clientFactory: playerClient,
        ),
      );
      server.broadcast({'type': 'error', 'message': 'room closed by host'});
      await pumpRealIo(tester, ms: 100);
      expect(find.text('Ведущий закрыл комнату.'), findsOneWidget);
    });

    wsTestWidgets('finished phase shows final message and leaderboard', (
      tester,
    ) async {
      server.snapshot = lobbySnapshot(
        role: 'player',
        scores: [scoreJson(id: 'p2', name: 'Борис', score: 80)],
      );
      await pumpConnected(
        tester,
        PlayerRoomPage(
          apiClient: ApiClient(baseUrl: 'http://x'),
          store: store,
          identity: identity,
          clientFactory: playerClient,
        ),
      );
      server.broadcast({'type': 'round', 'event': 'finished'});
      await pumpRealIo(tester, ms: 100);
      expect(
        find.text('Игра завершена!\nИтоги — на большом экране.'),
        findsOneWidget,
      );
      expect(find.text('Таблица лидеров'), findsOneWidget);
    });
  });
}
