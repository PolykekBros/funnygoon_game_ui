import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/host/room_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import 'host_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;

  setUp(() async {
    store = await loggedInStore();
  });

  Widget wrap(ApiClient client) => MaterialApp(
    theme: AppTheme.build(),
    home: RoomPage(
      apiClient: client,
      store: store,
      gameId: 'g1',
      gameTitle: 'Новогодняя вечеринка',
      // Long interval: tests advance time manually where needed.
      pollInterval: const Duration(hours: 1),
    ),
  );

  testWidgets('opens room, shows big code and roster', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/sessions') {
          expect(jsonDecode(request.body), {'game_id': 'g1'});
          expect(request.headers['authorization'], 'Bearer tok');
          return jsonResponse({'session': sessionJson(), 'room_code': 'ABCD'});
        }
        if (request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({
            'session': sessionJson(),
            'players': [
              playerJson(),
              playerJson(id: 'p2', name: 'Борис', emoji: '🐻', score: 300),
              playerJson(id: 'p3', name: 'Ушёл', isActive: false),
            ],
          });
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    expect(find.text('ABCD'), findsOneWidget);
    expect(find.text('Лобби — ждём игроков'), findsOneWidget);
    expect(find.text('Игроки (2/12)'), findsOneWidget);
    expect(find.text('Аня'), findsOneWidget);
    expect(find.text('Борис'), findsOneWidget);
    expect(find.text('Ушёл'), findsNothing);
    expect(find.text('300'), findsOneWidget);
    expect(find.text('Начать игру'), findsOneWidget);
  });

  testWidgets('start switches to running and offers finish', (tester) async {
    var status = 'lobby';
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/sessions') {
          return jsonResponse({'session': sessionJson(), 'room_code': 'ABCD'});
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/sessions/ABCD/start') {
          status = 'running';
          return jsonResponse(sessionJson(status: 'running'));
        }
        if (request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({
            'session': sessionJson(status: status),
            'players': [playerJson()],
          });
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Начать игру'));
    await tester.pumpAndSettle();

    expect(find.text('Игра идёт'), findsOneWidget);
    expect(find.text('Завершить игру'), findsOneWidget);
    expect(find.text('Начать игру'), findsNothing);
  });

  testWidgets('+100 sends delta and refreshes score', (tester) async {
    var score = 0;
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/sessions') {
          return jsonResponse({'session': sessionJson(), 'room_code': 'ABCD'});
        }
        if (request.url.path == '/api/sessions/ABCD/players/p1/score') {
          expect(jsonDecode(request.body), {'delta': 100});
          score += 100;
          return jsonResponse({'ok': true, 'score': score});
        }
        if (request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({
            'session': sessionJson(),
            'players': [playerJson(score: score)],
          });
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);

    await tester.ensureVisible(find.byTooltip('+100'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('+100'));
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('kick asks confirmation then removes player', (tester) async {
    var kicked = false;
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'POST' && request.url.path == '/api/sessions') {
          return jsonResponse({'session': sessionJson(), 'room_code': 'ABCD'});
        }
        if (request.method == 'DELETE' &&
            request.url.path == '/api/sessions/ABCD/players/p1') {
          kicked = true;
          return jsonResponse({}, status: 204);
        }
        if (request.url.path == '/api/sessions/ABCD') {
          return jsonResponse({
            'session': sessionJson(),
            'players': kicked ? [] : [playerJson()],
          });
        }
        fail('unexpected ${request.method} ${request.url}');
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byTooltip('Выгнать'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Выгнать'));
    await tester.pumpAndSettle();
    expect(find.text('Выгнать Аня?'), findsOneWidget);
    expect(kicked, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, 'Выгнать'));
    await tester.pumpAndSettle();
    expect(kicked, isTrue);
    expect(find.text('Аня'), findsNothing);
    expect(find.text('Игроки (0/12)'), findsOneWidget);
  });

  testWidgets('room creation failure shows friendly error', (tester) async {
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