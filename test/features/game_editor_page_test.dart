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

  Finder fieldWithLabel(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label,
  );

  Future<void> addRoundAndPick(WidgetTester tester, String moduleTitle) async {
    await tester.ensureVisible(find.text('Добавить раунд'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить раунд'));
    await tester.pump();
    await tester.tap(find.text('Выбрать модуль…'));
    await tester.pumpAndSettle();
    // The title also appears on the page behind the sheet — target the
    // tile inside the sheet's ListView and drag it well into view.
    final tile = find.descendant(
      of: find.byType(ListView),
      matching: find.widgetWithText(ListTile, moduleTitle),
    );
    await tester.dragUntilVisible(
      tile,
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tester.tap(tile);
    await tester.pumpAndSettle();
  }

  /// ensureVisible alone can leave the target center below the viewport
  /// bottom; drag it well into view so taps actually hit.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.dragUntilVisible(
      finder.first,
      find.byType(SingleChildScrollView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    // One more nudge: dragUntilVisible stops as soon as any part is visible.
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('rejects empty title', (tester) async {
    await tester.pumpWidget(
      wrap(
        client: clientWith(
          MockClient((_) async => throw StateError('no call')),
        ),
      ),
    );
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(find.text('Введите название игры.'), findsOneWidget);
  });

  testWidgets('new year round exposes participant count setting', (tester) async {
    await tester.pumpWidget(
      wrap(
        client: clientWith(MockClient((_) async => throw StateError('no call'))),
      ),
    );
    await addRoundAndPick(tester, 'Новогодний вызов');
    expect(fieldWithLabel('Участников на каждой картинке'), findsOneWidget);
  });

  testWidgets('rejects invalid slug in create mode', (tester) async {
    await tester.pumpWidget(
      wrap(
        client: clientWith(
          MockClient((_) async => throw StateError('no call')),
        ),
      ),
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

  testWidgets('rejects round without a module', (tester) async {
    await tester.pumpWidget(
      wrap(
        client: clientWith(
          MockClient((_) async => throw StateError('no call')),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await tester.ensureVisible(find.text('Добавить раунд'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить раунд'));
    await tester.pump();
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(find.text('Раунд 1: выберите модуль.'), findsOneWidget);
  });

  testWidgets('create posts form-built config and pops true', (tester) async {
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

    await tester.enterText(
      find.byType(TextField).at(0),
      'Новогодняя вечеринка',
    );
    await tester.enterText(find.byType(TextField).at(1), 'ny-party');
    await addRoundAndPick(tester, 'Ставки');

    await tester.enterText(fieldWithLabel('Вопрос для ставок'), 'Кто быстрее?');
    await tester.enterText(fieldWithLabel('Правильный числовой ответ'), '42');
    expect(fieldWithLabel('Время на ставку, сек'), findsNothing);
    await tester.enterText(
      fieldWithLabel('Бонус победителю сверх выигрыша'),
      '90',
    );
    // Untouched defaults stay out of the payload.

    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pumpAndSettle();

    expect(sent?['slug'], 'ny-party');
    expect(sent?['rounds'], [
      {
        'module': 'betting',
        'config': {
          'question': 'Кто быстрее?',
          'answer': 42,
          'scoring': {'winner_bonus': 90},
        },
      },
    ]);
  });

  testWidgets('guess questions require and save three host answers', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    final client = clientWith(
      MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(gameJson(), status: 201);
      }),
    );
    await tester.pumpWidget(wrap(client: client));
    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-guess');
    await addRoundAndPick(tester, 'Угадай, что ответил(а)');
    final toggle = find.text('Свои вопросы и варианты ответов');
    await reveal(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Вопрос 1'), 'Что удивило?');

    final save = find.text('Создать игру');
    await reveal(tester, save);
    await tester.tap(save);
    await tester.pump();
    expect(sent, isNull);
    expect(
      find.text('Раунд 1, вопрос 1: заполните вопрос и три варианта ответа.'),
      findsOneWidget,
    );

    const options = ['Снег', 'Салют', 'Ёлка'];
    for (var i = 0; i < options.length; i++) {
      final option = fieldWithLabel('Вариант ${i + 1} к вопросу 1');
      await reveal(tester, option);
      await tester.enterText(option, options[i]);
    }
    final score = fieldWithLabel('Очков за угаданный ответ');
    await reveal(tester, score);
    await tester.enterText(score, '45');
    await reveal(tester, save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(sent?['rounds'], [
      {
        'module': 'guess_the_answer',
        'config': {
          'questions': [
            {'text': 'Что удивило?', 'options': options},
          ],
          'scoring': {'per_award': 45},
        },
      },
    ]);
  });

  testWidgets('custom questions are built into config.questions', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    final client = clientWith(
      MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(gameJson(), status: 201);
      }),
    );
    await tester.pumpWidget(wrap(client: client));

    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await addRoundAndPick(tester, 'Самый смешной ответ');

    // Enable custom questions — seeded from the shipped pack.
    await tester.ensureVisible(find.text('Свои вопросы'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Свои вопросы'));
    await tester.pumpAndSettle();
    expect(fieldWithLabel('Вопрос 1'), findsOneWidget);

    await tester.enterText(fieldWithLabel('Вопрос 1'), 'Мой первый вопрос?');

    // Remove the untouched seeded questions 2..8 (always the second row).
    for (var i = 0; i < 7; i++) {
      final secondRemove = find.byTooltip('Убрать вопрос').at(1);
      await tester.ensureVisible(secondRemove);
      await tester.pumpAndSettle();
      await tester.tap(secondRemove);
      await tester.pumpAndSettle();
    }

    await reveal(tester, find.text('Добавить вопрос'));
    await tester.tap(find.text('Добавить вопрос'));
    await tester.pumpAndSettle();
    await tester.enterText(fieldWithLabel('Вопрос 2'), 'Мой второй вопрос?');

    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pumpAndSettle();

    final rounds = sent?['rounds'] as List;
    expect(rounds.single['module'], 'funniest_answer');
    expect(rounds.single['config'], {
      'questions': [
        {'text': 'Мой первый вопрос?'},
        {'text': 'Мой второй вопрос?'},
      ],
    });
  });

  testWidgets('unknown module falls back to raw JSON with validation', (
    tester,
  ) async {
    Map<String, dynamic>? sent;
    final client = clientWith(
      MockClient((request) async {
        sent = jsonDecode(request.body) as Map<String, dynamic>;
        return jsonResponse(gameJson(), status: 201);
      }),
    );
    await tester.pumpWidget(wrap(client: client));

    await tester.enterText(find.byType(TextField).at(0), 'Игра');
    await tester.enterText(find.byType(TextField).at(1), 'ny-1');
    await addRoundAndPick(tester, 'Другой модуль…');
    await reveal(tester, fieldWithLabel('Id модуля'));
    await tester.enterText(fieldWithLabel('Id модуля'), 'custom_mod');
    await tester.pump();

    // Malformed JSON blocks saving.
    await reveal(tester, fieldWithLabel('Config (JSON, необязательно)'));
    await tester.enterText(
      fieldWithLabel('Config (JSON, необязательно)'),
      '{not json',
    );
    await tester.pump();
    expect(find.text('Некорректный JSON'), findsOneWidget);
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pump();
    expect(find.text('Раунд 1: некорректный JSON в config.'), findsOneWidget);

    // Fixed JSON saves.
    await tester.enterText(
      fieldWithLabel('Config (JSON, необязательно)'),
      '{"scoring": {"points": 42}}',
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Создать игру'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Создать игру'));
    await tester.pumpAndSettle();
    expect(sent?['rounds'], [
      {
        'module': 'custom_mod',
        'config': {
          'scoring': {'points': 42},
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
      {'module': 'funniest_answer', 'config': <String, dynamic>{}},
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
