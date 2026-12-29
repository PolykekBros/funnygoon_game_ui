import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/host/games_page.dart';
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
    home: GamesPage(apiClient: client, store: store),
  );

  testWidgets('lists own and public games with badges', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/games');
        expect(request.headers['authorization'], 'Bearer tok');
        return jsonResponse([
          gameJson(),
          gameJson(
            id: 'g2',
            title: 'Чужая игра',
            ownerHostId: 'h2',
            isPublic: true,
          ),
        ]);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    expect(find.text('Новогодняя вечеринка'), findsOneWidget);
    expect(find.text('Чужая игра'), findsOneWidget);
    expect(find.text('моя'), findsOneWidget);
    expect(find.text('публичная'), findsOneWidget);
    expect(find.text('приватная'), findsOneWidget);
    // Edit/delete only on the own card.
    expect(find.text('Изменить'), findsOneWidget);
    expect(find.text('Удалить'), findsOneWidget);
  });

  testWidgets('delete asks for confirmation and calls API', (tester) async {
    var deleted = false;
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'DELETE') {
          expect(request.url.path, '/api/games/g1');
          deleted = true;
          return jsonResponse({}, status: 204);
        }
        return jsonResponse([gameJson()]);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    expect(find.text('Удалить игру?'), findsOneWidget);
    expect(deleted, isFalse);

    await tester.tap(find.widgetWithText(FilledButton, 'Удалить'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
  });

  testWidgets('cancel keeps the game', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (request.method == 'DELETE') {
          fail('must not delete on cancel');
        }
        return jsonResponse([gameJson()]);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Удалить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(find.text('Новогодняя вечеринка'), findsOneWidget);
  });

  testWidgets('empty library shows hint', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((_) async => jsonResponse([])),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();
    expect(
      find.text('Игр пока нет.\nСоздайте первую — соберите плейлист раундов 🎄'),
      findsOneWidget,
    );
  });

  testWidgets('load failure shows retry', (tester) async {
    var attempts = 0;
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((_) async {
        attempts++;
        if (attempts == 1) {
          return jsonResponse({
            'error': {'code': 'internal_error', 'message': 'x'},
          }, status: 500);
        }
        return jsonResponse([gameJson()]);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();
    expect(find.text('Ошибка на сервере. Попробуйте позже.'), findsOneWidget);

    await tester.ensureVisible(find.text('Повторить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Новогодняя вечеринка'), findsOneWidget);
  });
}