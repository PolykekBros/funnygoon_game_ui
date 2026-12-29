import 'dart:convert';

import 'package:funnygoon_game_ui/api/models.dart';
import 'package:funnygoon_game_ui/state/session_store.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

const hostJson = {
  'id': 'h1',
  'display_name': 'Дед Мороз',
  'created_at': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> gameJson({
  String id = 'g1',
  String slug = 'ny-party',
  String title = 'Новогодняя вечеринка',
  String? ownerHostId = 'h1',
  bool isPublic = false,
  List<Map<String, dynamic>>? rounds,
}) => {
  'id': id,
  'slug': slug,
  'title': title,
  'description': '',
  // Built at runtime so nested maps are Map<String, dynamic>, not const
  // Map<dynamic, dynamic> — same shape jsonDecode produces.
  'rounds': rounds ??
      [
        {
          'module': 'funniest_answer',
          'config': {
            'timers': {'input': 60},
          },
        },
        {'module': 'betting', 'config': <String, dynamic>{}},
      ],
  'is_public': isPublic,
  'owner_host_id': ownerHostId,
  'created_at': '2026-12-01T00:00:00Z',
  'updated_at': '2026-12-01T00:00:00Z',
};

Map<String, dynamic> sessionJson({
  String status = 'lobby',
  String roomCode = 'ABCD',
  Map<String, dynamic> state = const {},
}) => {
  'id': 's1',
  'game_id': 'g1',
  'host_id': 'h1',
  'room_code': roomCode,
  'status': status,
  'state': state,
  'created_at': '2026-12-01T00:00:00Z',
  'finished_at': null,
};

Map<String, dynamic> playerJson({
  String id = 'p1',
  String name = 'Аня',
  String emoji = '🦊',
  int score = 0,
  bool isActive = true,
}) => {
  'id': id,
  'session_id': 's1',
  'name': name,
  'emoji': emoji,
  'score': score,
  'is_active': isActive,
  'joined_at': '2026-12-01T00:00:00Z',
};

/// Fresh prefs + a logged-in host store for widget tests.
Future<SessionStore> loggedInStore() async {
  SharedPreferences.setMockInitialValues({});
  final store = SessionStore(await SharedPreferences.getInstance());
  await store.saveHost(
    token: 'tok',
    profile: Host(
      id: 'h1',
      displayName: 'Дед Мороз',
      createdAt: DateTime.utc(2026, 12, 1),
    ),
  );
  return store;
}