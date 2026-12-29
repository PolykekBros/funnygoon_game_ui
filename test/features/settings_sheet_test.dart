import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/features/settings/settings_sheet.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(await SharedPreferences.getInstance());
  });

  Widget wrap() => MaterialApp(
    theme: AppTheme.build(),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => showSettingsSheet(context, store),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );

  testWidgets('toggles persist sound and reduce-motion settings', (
    tester,
  ) async {
    await tester.pumpWidget(wrap());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('⚙️ Настройки'), findsOneWidget);
    expect(store.soundEnabled, isTrue);
    expect(store.reduceMotion, isFalse);

    await tester.tap(find.text('Звуки'));
    await tester.pumpAndSettle();
    expect(store.soundEnabled, isFalse);

    await tester.tap(find.text('Меньше анимаций'));
    await tester.pumpAndSettle();
    expect(store.reduceMotion, isTrue);

    // A fresh store on the same prefs sees the persisted values.
    final reloaded = SessionStore(await SharedPreferences.getInstance());
    expect(reloaded.soundEnabled, isFalse);
    expect(reloaded.reduceMotion, isTrue);
  });
}