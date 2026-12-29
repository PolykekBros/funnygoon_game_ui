import 'package:flutter_test/flutter_test.dart';
import 'package:funnygoon_game_ui/api/models.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SessionStore store;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = SessionStore(await SharedPreferences.getInstance());
  });

  test('host token + profile round-trip through prefs', () async {
    expect(store.isHostLoggedIn, isFalse);
    var notifications = 0;
    store.addListener(() => notifications++);

    final host = Host(
      id: 'h1',
      displayName: 'Дед Мороз',
      createdAt: DateTime.utc(2026, 12, 1),
    );
    await store.saveHost(token: 'tok', profile: host);

    expect(store.isHostLoggedIn, isTrue);
    expect(store.hostToken, 'tok');
    expect(store.hostProfile?.displayName, 'Дед Мороз');
    expect(notifications, 1);

    // A fresh store over the same prefs sees the persisted identity.
    final reopened = SessionStore(await SharedPreferences.getInstance());
    expect(reopened.hostToken, 'tok');
    expect(reopened.hostProfile?.id, 'h1');

    await store.clearHost();
    expect(store.isHostLoggedIn, isFalse);
    expect(store.hostProfile, isNull);
    expect(notifications, 2);
  });

  test('player identity round-trips for reconnect', () async {
    const identity = PlayerIdentity(
      roomCode: 'ABCD',
      playerId: 'p1',
      reconnectToken: 'rt',
      name: 'Ёлка',
      emoji: '🎄',
    );
    await store.savePlayerIdentity(identity);

    final reopened = SessionStore(await SharedPreferences.getInstance());
    final restored = reopened.playerIdentity!;
    expect(restored.roomCode, 'ABCD');
    expect(restored.playerId, 'p1');
    expect(restored.reconnectToken, 'rt');
    expect(restored.name, 'Ёлка');
    expect(restored.emoji, '🎄');

    await reopened.clearPlayerIdentity();
    expect(reopened.playerIdentity, isNull);
  });

  test('settings default and persist', () async {
    expect(store.soundEnabled, isTrue);
    expect(store.reduceMotion, isFalse);

    await store.setSoundEnabled(false);
    await store.setReduceMotion(true);

    final reopened = SessionStore(await SharedPreferences.getInstance());
    expect(reopened.soundEnabled, isFalse);
    expect(reopened.reduceMotion, isTrue);
  });
}