import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/api/models.dart';
import 'package:funnygoon_game_ui/features/landing/landing_page.dart';
import 'package:funnygoon_game_ui/features/player/player_join_page.dart';
import 'package:funnygoon_game_ui/features/screen/screen_code_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

const _hostJson = {
  'id': 'h1',
  'display_name': 'Дед Мороз',
  'created_at': '2026-12-01T00:00:00Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(await SharedPreferences.getInstance());
    // Snowfall/garland repeat forever; pumpAndSettle would never settle.
    await store.setReduceMotion(true);
  });

  Widget wrap(ApiClient client) => MaterialApp(
    theme: AppTheme.build(),
    home: LandingPage(
      apiClient: client,
      store: store,
      // Long interval: no surprise periodic timers inside tests.
      healthPollInterval: const Duration(hours: 1),
    ),
  );

  ApiClient clientWith({
    bool healthy = true,
    int meStatus = 200,
  }) => ApiClient(
    baseUrl: 'http://x',
    httpClient: MockClient((request) async {
      if (request.url.path == '/healthz') {
        return healthy
            ? _json({'status': 'ok'})
            : _json({'error': {'code': 'internal_error', 'message': 'x'}},
                status: 500);
      }
      if (request.url.path == '/api/hosts/me') {
        return meStatus == 200
            ? _json(_hostJson)
            : _json({
                'error': {'code': 'unauthorized', 'message': 'bad token'},
              }, status: meStatus);
      }
      return _json({'error': {'code': 'not_found', 'message': 'x'}},
          status: 404);
    }),
  );

  testWidgets('shows three roles and online health chip', (tester) async {
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    expect(find.text('Экран'), findsOneWidget);
    expect(find.text('Ведущий'), findsOneWidget);
    expect(find.text('Игрок'), findsOneWidget);
    expect(find.text('Сервер доступен'), findsOneWidget);
  });

  testWidgets('shows offline chip when server is down', (tester) async {
    await tester.pumpWidget(wrap(clientWith(healthy: false)));
    await tester.pumpAndSettle();
    expect(find.text('Сервер недоступен'), findsOneWidget);
  });

  testWidgets('host card opens auth page', (tester) async {
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ведущий'));
    await tester.pumpAndSettle();
    expect(find.text('🎅 Вход ведущего'), findsOneWidget);
  });

  testWidgets('screen card opens code entry', (tester) async {
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Экран'));
    await tester.pumpAndSettle();
    expect(find.byType(ScreenCodePage), findsOneWidget);
    expect(find.text('Экран для телевизора'), findsOneWidget);
  });

  testWidgets('player card opens join page', (tester) async {
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Игрок'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerJoinPage), findsOneWidget);
    expect(find.text('Войти в комнату'), findsOneWidget);
  });

  testWidgets('QR join code opens join page with prefilled code', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: LandingPage(
          apiClient: clientWith(),
          store: store,
          healthPollInterval: const Duration(hours: 1),
          initialJoinCode: 'QCCG',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PlayerJoinPage), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, 'QCCG');
  });

  testWidgets('stored player identity shows rejoin card', (tester) async {
    await store.savePlayerIdentity(
      const PlayerIdentity(
        roomCode: 'ABCD',
        playerId: 'p1',
        reconnectToken: 'rtok',
        name: 'Аня',
        emoji: '🦊',
      ),
    );
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    expect(find.text('Вернуться как Аня'), findsOneWidget);
    expect(find.text('Комната ABCD'), findsOneWidget);
  });

  testWidgets('stored valid token shows profile name', (tester) async {
    await store.saveHost(
      token: 'tok',
      profile: Host(
        id: 'h1',
        displayName: 'Дед Мороз',
        createdAt: DateTime.utc(2026, 12, 1),
      ),
    );
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();
    expect(find.text('Вы вошли как Дед Мороз'), findsOneWidget);
  });

  testWidgets('settings button opens sheet with persisted toggles', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(clientWith()));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    expect(find.text('⚙️ Настройки'), findsOneWidget);

    // setUp already enabled reduce-motion for stable pumps; toggle it off.
    expect(store.reduceMotion, isTrue);
    await tester.tap(find.text('Меньше анимаций'));
    await tester.pumpAndSettle();
    expect(store.reduceMotion, isFalse);
    // Re-enable so the infinite snowfall doesn't break test teardown.
    await store.setReduceMotion(true);
  });

  testWidgets('revoked stored token is cleared on startup', (tester) async {
    await store.saveHost(
      token: 'bad',
      profile: Host(
        id: 'h1',
        displayName: 'Дед Мороз',
        createdAt: DateTime.utc(2026, 12, 1),
      ),
    );
    await tester.pumpWidget(wrap(clientWith(meStatus: 401)));
    await tester.pumpAndSettle();

    expect(store.isHostLoggedIn, isFalse);
    expect(find.text('Создавайте игры и управляйте комнатой'), findsOneWidget);
  });
}