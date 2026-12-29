import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/host/sessions_history_page.dart';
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
    home: SessionsHistoryPage(apiClient: client, store: store),
  );

  testWidgets('finished session shows sorted final scores', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/api/sessions');
        expect(request.headers['authorization'], 'Bearer tok');
        return jsonResponse([
          sessionJson(
            status: 'finished',
            state: {
              'final_scores': [
                {
                  'player_id': 'p1',
                  'name': 'Аня',
                  'emoji': '🦊',
                  'score': 200,
                  'is_active': true,
                },
                {
                  'player_id': 'p2',
                  'name': 'Борис',
                  'emoji': '🐻',
                  'score': 500,
                  'is_active': true,
                },
              ],
            },
          ),
          sessionJson(status: 'aborted', roomCode: 'WXYZ'),
        ]);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    expect(find.text('ABCD'), findsOneWidget);
    expect(find.text('WXYZ'), findsOneWidget);
    expect(find.text('завершена'), findsOneWidget);
    expect(find.text('прервана'), findsOneWidget);
    expect(find.text('🥇'), findsOneWidget);
    expect(find.text('🥈'), findsOneWidget);

    // Winner (Борис, 500) rendered above Аня (200).
    final borisY = tester.getTopLeft(find.text('Борис')).dy;
    final anyaY = tester.getTopLeft(find.text('Аня')).dy;
    expect(borisY, lessThan(anyaY));
    expect(find.text('500'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);
  });

  testWidgets('empty history shows hint', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((_) async => jsonResponse([])),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();
    expect(find.text('Пока нет сыгранных комнат 🎄'), findsOneWidget);
  });
}