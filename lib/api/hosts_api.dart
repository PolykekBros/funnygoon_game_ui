import 'api_client.dart';
import 'models.dart';

/// Hosts endpoints: registration + profile.
class HostsApi {
  const HostsApi(this._client);

  final ApiClient _client;

  /// POST /api/hosts — register; the token is returned exactly once.
  Future<({Host host, String token})> register(String displayName) async {
    final body =
        await _client.post('/api/hosts', body: {'display_name': displayName})
            as Map<String, dynamic>;
    return (
      host: Host.fromJson(body['host'] as Map<String, dynamic>),
      token: body['token'] as String,
    );
  }

  /// GET /api/hosts/me — validate a stored token and fetch the profile.
  Future<Host> me(String token) async {
    final body = await _client.get('/api/hosts/me', token: token)
        as Map<String, dynamic>;
    return Host.fromJson(body);
  }
}