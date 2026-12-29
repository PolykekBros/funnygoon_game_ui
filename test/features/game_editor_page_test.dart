import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/api/models.dart';
import 'package:funnygoon_game_ui/features/host/game_editor_page.dart';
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

  Widget wrap({Game? game, required ApiClient client}) => MaterialApp(
    theme: AppTheme.build(),
    home: GameEditorPage(apiClient: client, store: store, game: game),
  );

  ApiClient clientWith(MockClient mock) =>
      ApiClient(baseUrl: 'http://x', httpClient: mock);

  testWidgets('rejects empty title', (tester) async {
    await tester.pumpWidget(
      wrap(client: clientWith(MockClient((_) async => throw StateError('no call')))),
    );
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(find.text('Введите название игры.'), findsOneWidget);
  });

  testWidgets('rejects invalid slug in create mode', (tester) async {
    await tester.pumpWidget(
      wrap(client: clientWith(MockClient((_) async => throw StateError('no call')))),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'Плохой Slug');
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(
      find.text(
        'Slug: латиница в нижнем регистре, цифры, дефис и подчёркивание.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('rejects malformed config JSON per round', (tester) async {
    await tester.pumpWidget(
      wrap(client: clientWith(MockClient((_) async => throw StateError('no call')))),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await tester.tap(find.text('Добавить раунд'));
    await tester.pump();

    // Pick a known module from the picker.
    await tester.tap(find.text('Выбрать модуль…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ставки'));
    await tester.pumpAndSettle();

    // Config field is the last TextField on the page.
    await tester.enterText(find.byType(TextField).last, '{not json');
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(
      find.text('Раунд 1: некорректный JSON в config.'),
      findsOneWidget,
    );
  });

  testWidgets('rejects config that is not a JSON object', (tester) async {
    await tester.pumpWidget(
      wrap(client: clientWith(MockClient((_) async => throw StateError('no call')))),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await tester.tap(find.text('Добавить раунд'));
    await tester.pump();
    await tester.tap(find.text('Выбрать модуль…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ставки'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '[1,2]');
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(
      find.text('Раунд 1: config должен быть JSON-объектом.'),
      findsOneWidget,
    );
  });

  testWidgets('create posts slug, rounds and pops true', (tester) async {
    Map<String, dynamic>? sent;
    final client = clientWith(
      MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/games');
        expect(request.headers['authorization'], 'Bearer tok');
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(gameJson(), status: 201);
      }),
    );
    await tester.pumpWidget(wrap(client: client));

    await tester.enterText(find.byType(TextField).at(0), 'Новогодняя вечеринка');
    await tester.enterText(find.byType(TextField).at(1), 'ny-party');
    await tester.tap(find.text('Добавить раунд'));
    await tester.pump();
    await tester.tap(find.text('Выбрать модуль…'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ставки'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).last,
      '{"timers": {"bet": 30}}',
    );

    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pumpAndSettle();

    expect(sent?['slug'], 'ny-party');
    expect(sent?['rounds'], [
      {
        'module': 'betting',
        'config': {
          'timers': {'bet': 30},
        },
      },
    ]);
  });

  testWidgets('edit mode disables slug and PATCHes playlist', (tester) async {
    Map<String, dynamic>? sent;
    final game = Game.fromJson(gameJson());
    final client = clientWith(
      MockClient((request) async {
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/games/g1');
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(gameJson());
      }),
    );
    await tester.pumpWidget(wrap(game: game, client: client));

    // Slug field locked; existing playlist rendered with module titles.
    final slugField = tester.widget<TextField>(find.byType(TextField).at(1));
    expect(slugField.enabled, isFalse);
    expect(find.text('1. Самый смешной ответ'), findsNothing);
    expect(find.text('Самый смешной ответ'), findsOneWidget);
    expect(find.text('Ставки'), findsOneWidget);

    // Remove the second round, then save.
    await tester.ensureVisible(find.byTooltip('Убрать раунд').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Убрать раунд').last);
    await tester.pump();
    await tester.ensureVisible(find.text('Сохранить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(sent?['rounds'], [
      {
        'module': 'funniest_answer',
        'config': {
          'timers': {'input': 60},
        },
      },
    ]);
    expect(sent?.containsKey('slug'), isFalse);
  });

  testWidgets('server error is shown in Russian', (tester) async {
    final client = clientWith(
      MockClient(
        (_) async => jsonResponse({
          'error': {'code': 'conflict', 'message': 'slug already exists'},
        }, status: 409),
      ),
    );
    await tester.pumpWidget(wrap(client: client));
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pumpAndSettle();
    expect(find.text('slug already exists'), findsOneWidget);
  });
}