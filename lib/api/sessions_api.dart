import 'api_client.dart';
import 'models.dart';

/// Session (room) lifecycle, join, score adjustment, kick.
class SessionsApi {
  const SessionsApi(this._client);

  final ApiClient _client;

  /// POST /api/sessions — open a room; [gameId] null = free-play lobby.
  Future<Session> create({required String token, String? gameId}) async {
    final body = await _client.post(
      '/api/sessions',
      token: token,
      body: {'game_id': gameId},
    ) as Map<String, dynamic>;
    return Session.fromJson(body['session'] as Map<String, dynamic>);
  }

  /// GET /api/sessions — host's session history.
  Future<List<Session>> history({required String token}) async {
    final body = await _client.get('/api/sessions', token: token) as List;
    return body
        .whereType<Map<String, dynamic>>()
        .map(Session.fromJson)
        .toList();
  }

  /// GET /api/sessions/{code} — public room info + roster.
  Future<({Session session, List<Player> players})> info(String code) async {
    final body = await _client.get('/api/sessions/$code')
        as Map<String, dynamic>;
    return (
      session: Session.fromJson(body['session'] as Map<String, dynamic>),
      players: (body['players'] as List)
          .whereType<Map<String, dynamic>>()
          .map(Player.fromJson)
          .toList(),
    );
  }

  /// POST /api/sessions/{code}/join — player joins; token persists for reconnect.
  Future<JoinResult> join(String code, {required String name, required String emoji}) async {
    final body = await _client.post(
      '/api/sessions/$code/join',
      body: {'name': name, 'emoji': emoji},
    ) as Map<String, dynamic>;
    return JoinResult.fromJson(body);
  }

  Future<Session> start(String code, {required String token}) async {
    final body = await _client.post('/api/sessions/$code/start', token: token)
        as Map<String, dynamic>;
    return Session.fromJson(body);
  }

  Future<Session> finish(String code, {required String token}) async {
    final body = await _client.post('/api/sessions/$code/finish', token: token)
        as Map<String, dynamic>;
    return Session.fromJson(body);
  }

  Future<void> abort(String code, {required String token}) =>
      _client.delete('/api/sessions/$code', token: token);

  /// Host manual ± score. In lobby returns the new score; mid-game the
  /// runtime applies it asynchronously and only `{ok: true}` comes back.
  Future<int?> adjustScore(
    String code,
    String playerId, {
    required String token,
    required int delta,
  }) async {
    final body = await _client.post(
      '/api/sessions/$code/players/$playerId/score',
      token: token,
      body: {'delta': delta},
    ) as Map<String, dynamic>;
    return (body['score'] as num?)?.toInt();
  }

  Future<void> kick(String code, String playerId, {required String token}) =>
      _client.delete('/api/sessions/$code/players/$playerId', token: token);
}