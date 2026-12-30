import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/sdui/sdui_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/betting_control_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/button_grid_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/leaderboard_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/player_list_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/text_display_view.dart';
import 'package:funnygoon_game_ui/sdui/widgets/text_input_view.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpView(
    WidgetTester tester,
    Map<String, dynamic> view, {
    SduiAction? onAction,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SduiRegistry.build(view, onAction: onAction),
          ),
        ),
      ),
    );
  }

  testWidgets('registry maps every known primitive', (tester) async {
    final cases = <Map<String, dynamic>, Type>{
      {'type': 'text_display', 'text': 'x'}: TextDisplayView,
      {'type': 'text_input'}: TextInputView,
      {'type': 'button_grid', 'buttons': <Object>[]}: ButtonGridView,
      {'type': 'betting_control', 'min': 0, 'max': 100, 'bank': 100}:
          BettingControlView,
      {'type': 'player_list', 'players': <Object>[]}: PlayerListView,
      {'type': 'leaderboard', 'scores': <Object>[]}: LeaderboardView,
    };
    for (final entry in cases.entries) {
      await pumpView(tester, entry.key);
      expect(
        find.byType(entry.value),
        findsOneWidget,
        reason: 'type ${entry.key['type']}',
      );
    }
  });

  testWidgets('unknown type renders fallback, never crashes', (tester) async {
    await pumpView(tester, {'type': 'hologram_3000'});
    expect(find.byType(UnknownView), findsOneWidget);
    expect(find.textContaining('hologram_3000'), findsOneWidget);
    await pumpView(tester, {});
    expect(find.byType(UnknownView), findsOneWidget);
  });

  testWidgets('text_display shows title and text', (tester) async {
    await pumpView(tester, {
      'type': 'text_display',
      'title': 'Раунд 1',
      'text': 'Кто украл оливье?',
    });
    expect(find.text('Раунд 1'), findsOneWidget);
    expect(find.text('Кто украл оливье?'), findsOneWidget);
  });

  testWidgets('text_input submits text once', (tester) async {
    final actions = <Map<String, dynamic>>[];
    await pumpView(tester, {
      'type': 'text_input',
      'prompt': 'Ваш ответ',
      'max_length': 120,
    }, onAction: actions.add);
    await tester.enterText(find.byType(TextField), '  Дед Мороз  ');
    await tester.tap(find.text('Отправить'));
    await tester.pump();
    expect(actions, [
      {'text': 'Дед Мороз'},
    ]);
    expect(find.text('Отправлено'), findsOneWidget);
    // Second tap must not resend.
    await tester.tap(find.text('Отправлено'), warnIfMissed: false);
    await tester.pump();
    expect(actions, hasLength(1));
  });

  testWidgets('text_input ignores empty submit', (tester) async {
    final actions = <Map<String, dynamic>>[];
    await pumpView(tester, {'type': 'text_input'}, onAction: actions.add);
    await tester.tap(find.text('Отправить'));
    await tester.pump();
    expect(actions, isEmpty);
  });

  testWidgets('button_grid sends choice and locks after pick', (tester) async {
    final actions = <Map<String, dynamic>>[];
    await pumpView(tester, {
      'type': 'button_grid',
      'buttons': [
        {'id': 'truth', 'label': 'Правда'},
        {'id': 'lie', 'label': 'Ложь'},
      ],
    }, onAction: actions.add);
    await tester.tap(find.text('Правда'));
    await tester.pump();
    expect(actions, [
      {'choice': 'truth'},
    ]);
    await tester.tap(find.text('Ложь'), warnIfMissed: false);
    await tester.pump();
    expect(actions, hasLength(1));
  });

  testWidgets(
    'legacy empty button table displays a message instead of throwing',
    (tester) async {
      await pumpView(tester, {
        'type': 'button_grid',
        'buttons': <String, dynamic>{},
      });
      expect(find.text('Нет доступных вариантов ответа.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('betting_control sends stake and guess', (tester) async {
    final actions = <Map<String, dynamic>>[];
    await pumpView(tester, {
      'type': 'betting_control',
      'min': 50,
      'max': 200,
      'bank': 300,
    }, onAction: actions.add);
    expect(find.text('Ваш банк: 300'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '42');
    await tester.enterText(find.byType(TextField).at(1), '50');
    await tester.pump();
    await tester.ensureVisible(find.text('Поставить'));
    await tester.tap(find.text('Поставить'));
    await tester.pump();
    expect(actions, [
      {'stake': 50, 'guess': 42},
    ]);
    expect(find.text('Ставка отправлена'), findsOneWidget);
  });

  testWidgets('betting_control blocks bet when bank too small', (tester) async {
    final actions = <Map<String, dynamic>>[];
    await pumpView(tester, {
      'type': 'betting_control',
      'min': 100,
      'max': 200,
      'bank': 50,
    }, onAction: actions.add);
    expect(find.text('Недостаточно очков для ставки'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await tester.pump();
    expect(actions, isEmpty);
  });

  testWidgets('legacy timer views are not displayed', (tester) async {
    await pumpView(tester, {'type': 'timer', 'seconds': 4});
    expect(find.text('4'), findsNothing);
    expect(find.byType(UnknownView), findsNothing);
  });

  testWidgets('player_list renders roster chips', (tester) async {
    await pumpView(tester, {
      'type': 'player_list',
      'players': [
        {'id': 'p1', 'name': 'Аня', 'emoji': '🎄', 'is_active': true},
        {'id': 'p2', 'name': 'Боря', 'emoji': '⛄', 'is_active': false},
      ],
    });
    expect(find.text('Игроки (2)'), findsOneWidget);
    expect(find.text('Аня'), findsOneWidget);
    expect(find.text('Боря'), findsOneWidget);
  });

  testWidgets('leaderboard sorts by score and shows medals', (tester) async {
    await pumpView(tester, {
      'type': 'leaderboard',
      'scores': [
        {'player_id': 'p1', 'name': 'Аня', 'emoji': '🎄', 'score': 100},
        {'player_id': 'p2', 'name': 'Боря', 'emoji': '⛄', 'score': 500},
      ],
    });
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsOneWidget);
    final names = tester
        .widgetList<Text>(find.byType(Text))
        .map((t) => t.data)
        .where((t) => t == 'Аня' || t == 'Боря')
        .toList();
    expect(names, ['Боря', 'Аня']);
  });
}
