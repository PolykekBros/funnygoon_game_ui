@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/screen/screen_code_page.dart';
import 'package:funnygoon_game_ui/features/screen/screen_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:funnygoon_game_ui/ws/messages.dart';
import 'package:funnygoon_game_ui/ws/ws_client.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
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
    server.snapshot = lobbySnapshot(role: 'screen');
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  WsClient screenClient() => WsClient(
    baseUrl: server.baseUrl,
    roomCode: 'ABCD',
    role: WsRole.screen,
    pingInterval: const Duration(hours: 1),
  );

  Future<void> pumpConnected(WidgetTester tester, Widget home) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.build(), home: home));
    await pumpRealIo(tester);
  }

  wsTestWidgets('code entry preflights and opens the TV screen', (
    tester,
  ) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({'session': sessionJson(), 'players': []});
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );
    server.snapshot = lobbySnapshot(role: 'screen', scores: [scoreJson()]);
    await pumpConnected(
      tester,
      ScreenCodePage(
        apiClient: client,
        store: store,
        clientFactory: screenClient,
      ),
    );

    await tester.enterText(find.byType(TextField), 'abcd');
    await tester.tap(find.text('Открыть экран'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    await pumpRealIo(tester);

    expect(find.byType(ScreenPage), findsOneWidget);
    expect(server.lastQuery, {'role': 'screen'});
    expect(
      find.descendant(of: find.byType(ScreenPage), matching: find.text('ABCD')),
      findsOneWidget,
    );
  });

  wsTestWidgets('lobby shows join code and player roster', (tester) async {
    server.snapshot = lobbySnapshot(
      role: 'screen',
      scores: [
        scoreJson(),
        scoreJson(id: 'p2', name: 'Борис', emoji: '🐻'),
      ],
    );
    await pumpConnected(
      tester,
      ScreenPage(
        apiClient: ApiClient(baseUrl: 'http://x'),
        store: store,
        roomCode: 'ABCD',
        clientFactory: screenClient,
      ),
    );
    expect(find.text('Заходите с телефона и вводите код:'), findsOneWidget);
    expect(find.text('ABCD'), findsOneWidget);
    expect(find.text('Или наведите камеру телефона на QR-код'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Игроки (2)'), findsOneWidget);
    expect(find.text('Аня'), findsOneWidget);
    expect(find.text('Борис'), findsOneWidget);
  });

  wsTestWidgets('running round shows banner and screen view', (tester) async {
    server.snapshot = runningSnapshot(
      role: 'screen',
      title: 'Название с сервера',
      view: {'type': 'text_display', 'text': 'Кто съел мандарины?'},
    );
    await pumpConnected(
      tester,
      ScreenPage(
        apiClient: ApiClient(baseUrl: 'http://x'),
        store: store,
        roomCode: 'ABCD',
        clientFactory: screenClient,
      ),
    );
    expect(find.text('Раунд 1 из 2 — Название с сервера'), findsOneWidget);
    server.broadcast({
      'type': 'round',
      'event': 'started',
      'module': 'betting',
      'index': 2,
      'total': 2,
      'title': 'Ставки',
    });
    expect(find.text('Кто съел мандарины?'), findsOneWidget);
    await pumpRealIo(tester, ms: 100);
    expect(find.text('Раунд 2 из 2 — Ставки'), findsOneWidget);
    expect(find.text('Кто съел мандарины?'), findsNothing);
  });

  wsTestWidgets('playlist done shows intermediate leaderboard', (tester) async {
    server.snapshot = runningSnapshot(
      role: 'screen',
      module: 'funniest_answer',
      scores: [scoreJson(score: 500)],
    );
    await pumpConnected(
      tester,
      ScreenPage(
        apiClient: ApiClient(baseUrl: 'http://x'),
        store: store,
        roomCode: 'ABCD',
        clientFactory: screenClient,
      ),
    );
    server.broadcast({'type': 'round', 'event': 'completed'});
    await pumpRealIo(tester, ms: 100);
    expect(find.text('🏆 Промежуточные итоги'), findsOneWidget);
    expect(find.text('Таблица лидеров'), findsOneWidget);
    expect(find.text('500'), findsOneWidget);
  });

  wsTestWidgets('finished shows final podium', (tester) async {
    server.snapshot = lobbySnapshot(
      role: 'screen',
      scores: [scoreJson(score: 700)],
    );
    await pumpConnected(
      tester,
      ScreenPage(
        apiClient: ApiClient(baseUrl: 'http://x'),
        store: store,
        roomCode: 'ABCD',
        clientFactory: screenClient,
      ),
    );
    server.broadcast({'type': 'round', 'event': 'finished'});
    await pumpRealIo(tester, ms: 100);
    expect(find.text('🎉 Итоги игры 🎉'), findsOneWidget);
    expect(find.text('700'), findsOneWidget);
  });

  wsTestWidgets('room closed shows exit overlay', (tester) async {
    await pumpConnected(
      tester,
      ScreenPage(
        apiClient: ApiClient(baseUrl: 'http://x'),
        store: store,
        roomCode: 'ABCD',
        clientFactory: screenClient,
      ),
    );
    server.broadcast({'type': 'error', 'message': 'room closed by host'});
    await pumpRealIo(tester, ms: 100);
    expect(find.text('Ведущий закрыл комнату.'), findsOneWidget);
    expect(find.text('На главную'), findsOneWidget);
  });
}
