import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/api_client.dart';
import 'package:funnygoon_game_ui/features/host/diagnostics_page.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _metricsText = '''
# TYPE funnygoon_rooms gauge
funnygoon_rooms 2
# TYPE funnygoon_players gauge
funnygoon_players 7
# TYPE funnygoon_ws_connections gauge
funnygoon_ws_connections 9
# TYPE funnygoon_rounds_started_total counter
funnygoon_rounds_started_total 14
# TYPE funnygoon_rate_limited_total counter
funnygoon_rate_limited_total 1
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(await SharedPreferences.getInstance());
  });

  group('parseMetrics', () {
    test('skips comments and keeps numeric samples', () {
      final samples = parseMetrics(_metricsText);
      expect(samples.length, 5);
      expect(samples.first.name, 'funnygoon_rooms');
      expect(samples.first.value, 2);
      expect(samples.last.name, 'funnygoon_rate_limited_total');
      expect(samples.last.value, 1);
    });

    test('strips labels and ignores non-numeric lines', () {
      final samples = parseMetrics(
        'foo{bar="baz"} 3.5\nbroken line here\n\n# comment\n',
      );
      expect(samples.length, 1);
      expect(samples.single.name, 'foo');
      expect(samples.single.value, 3.5);
    });
  });

  Widget wrap(ApiClient client) => MaterialApp(
    theme: AppTheme.build(),
    home: DiagnosticsPage(apiClient: client, store: store),
  );

  testWidgets('renders metrics with friendly labels', (tester) async {
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/metrics');
        return http.Response(_metricsText, 200);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    expect(find.text('Открытых комнат'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Игроков в комнатах'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('Раундов начато'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
  });

  testWidgets('network failure shows error with retry', (tester) async {
    var fail = true;
    final client = ApiClient(
      baseUrl: 'http://x',
      httpClient: MockClient((request) async {
        if (fail) throw http.ClientException('down');
        return http.Response(_metricsText, 200);
      }),
    );
    await tester.pumpWidget(wrap(client));
    await tester.pumpAndSettle();

    expect(
      find.text('Нет связи с сервером. Проверьте подключение.'),
      findsOneWidget,
    );

    fail = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Открытых комнат'), findsOneWidget);
  });
}