import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/features/room/join_qr.dart';
import 'package:funnygoon_game_ui/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  group('joinUrlFor', () {
    test('non-web uses the API base URL', () {
      expect(
        joinUrlFor('ABCD', apiBaseUrl: 'http://192.168.0.10:8090'),
        'http://192.168.0.10:8090/?join=ABCD',
      );
    });
  });

  testWidgets('JoinQrCode renders a QR for the join URL', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.build(),
        home: const Scaffold(
          body: Center(
            child: JoinQrCode(url: 'http://x/?join=ABCD', size: 120),
          ),
        ),
      ),
    );
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.semanticsLabel, contains('http://x/?join=ABCD'));
    expect(qr.size, 120);
  });
}