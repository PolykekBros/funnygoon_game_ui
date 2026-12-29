import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Lets real socket/timer events run between widget frames.
///
/// `testWidgets` executes the body in a FakeAsync zone where real I/O
/// completions never fire; `runAsync` escapes it, so the fake WS server
/// actually receives connections while `tester.pump` renders frames.
Future<void> pumpRealIo(WidgetTester tester, {int ms = 400}) async {
  await tester.runAsync(() async {
    for (var i = 0; i < ms ~/ 20; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  });
}

/// Unmounts the tree and lets real socket close handshakes finish, so no
/// fake-zone close timers leak past the end of the test.
Future<void> teardownRealIo(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await pumpRealIo(tester, ms: 100);
}

/// Pumps real I/O until [done] (e.g. a frame reached the fake server).
Future<void> waitForIo(
  WidgetTester tester,
  bool Function() done, {
  int timeoutMs = 2000,
}) async {
  await tester.runAsync(() async {
    for (var i = 0; i < timeoutMs ~/ 20 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  });
  expect(done(), isTrue, reason: 'condition not met within ${timeoutMs}ms');
  await tester.pump();
}
