import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/api/hosts_api.dart';
import 'package:funnygoon_game_ui/features/host/host_auth_page.dart';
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
  });

  HostsApi apiWith(MockClient mock) =>
      HostsApi(ApiClient(baseUrl: 'http://x', httpClient: mock));

  Widget wrap(HostsApi api, {VoidCallback? onAuthenticated}) => MaterialApp(
    theme: AppTheme.build(),
    home: HostAuthPage(
      hostsApi: api,
      store: store,
      onAuthenticated: onAuthenticated,
    ),
  );

  testWidgets('register shows one-time token and persists it', (tester) async {
    final api = apiWith(
      MockClient((request) async {
        expect(request.url.path, '/api/hosts');
        return _json({'host': _hostJson, 'token': 'secret-token'}, status: 201);
      }),
    );
    await tester.pumpWidget(wrap(api));

    await tester.enterText(find.byType(TextField).first, 'Дед Мороз');
    await tester.tap(find.text('Создать ведущего'));
    await tester.pumpAndSettle();

    expect(find.text('secret-token'), findsOneWidget);
    expect(store.hostToken, 'secret-token');
    expect(store.hostProfile?.displayName, 'Дед Мороз');
  });

  testWidgets('login with existing token validates via /me', (tester) async {
    var authenticated = false;
    final api = apiWith(
      MockClient((request) async {
        expect(request.url.path, '/api/hosts/me');
        expect(request.headers['authorization'], 'Bearer tok');
        return _json(_hostJson);
      }),
    );
    await tester.pumpWidget(
      wrap(api, onAuthenticated: () => authenticated = true),
    );

    await tester.enterText(find.byType(TextField).last, 'tok');
    await tester.tap(find.text('Войти по токену'));
    await tester.pumpAndSettle();

    expect(store.hostToken, 'tok');
    expect(authenticated, isTrue);
  });

  testWidgets('bad token shows friendly Russian error', (tester) async {
    final api = apiWith(
      MockClient(
        (_) async => _json({
          'error': {'code': 'unauthorized', 'message': 'invalid token'},
        }, status: 401),
      ),
    );
    await tester.pumpWidget(wrap(api));

    await tester.enterText(find.byType(TextField).last, 'bad');
    await tester.tap(find.text('Войти по токену'));
    await tester.pumpAndSettle();

    expect(find.text('Неверный токен. Войдите заново.'), findsOneWidget);
    expect(store.isHostLoggedIn, isFalse);
  });
}
