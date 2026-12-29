import 'api_client.dart';
import 'models.dart';

/// Game-definition CRUD (`/api/games`).
class GamesApi {
  const GamesApi(this._client);

  final ApiClient _client;

  /// GET /api/games — public games, plus own when a token is given.
  Future<List<Game>> list({String? token}) async {
    final body = await _client.get('/api/games', token: token) as List;
    return body
        .whereType<Map<String, dynamic>>()
        .map(Game.fromJson)
        .toList();
  }

  Future<Game> get(String id, {String? token}) async {
    final body = await _client.get('/api/games/$id', token: token)
        as Map<String, dynamic>;
    return Game.fromJson(body);
  }

  Future<Game> create({
    required String token,
    required String slug,
    required String title,
    String description = '',
    bool isPublic = false,
    List<RoundSpec> rounds = const [],
  }) async {
    final body = await _client.post(
      '/api/games',
      token: token,
      body: {
        'slug': slug,
        'title': title,
        'description': description,
        'is_public': isPublic,
        'rounds': rounds.map((r) => r.toJson()).toList(),
      },
    ) as Map<String, dynamic>;
    return Game.fromJson(body);
  }

  /// PATCH accepts any subset of title / description / rounds / is_public.
  Future<Game> update(
    String id, {
    required String token,
    String? title,
    String? description,
    bool? isPublic,
    List<RoundSpec>? rounds,
  }) async {
    final body = await _client.patch(
      '/api/games/$id',
      token: token,
      body: {
        'title': ?title,
        'description': ?description,
        'is_public': ?isPublic,
        if (rounds != null) 'rounds': rounds.map((r) => r.toJson()).toList(),
      },
    ) as Map<String, dynamic>;
    return Game.fromJson(body);
  }

  Future<void> delete(String id, {required String token}) =>
      _client.delete('/api/games/$id', token: token);
}