import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_exception.dart';

/// Thin JSON REST client for funnygoon-game-api.
///
/// Base URL comes from `--dart-define=API_BASE_URL=…` (default local dev).
/// The host bearer token is attached per-request by callers that have one.
class ApiClient {
  ApiClient({http.Client? httpClient, String? baseUrl})
    : _http = httpClient ?? http.Client(),
      baseUrl = (baseUrl ?? defaultBaseUrl).replaceAll(RegExp(r'/+$'), '');

  static const defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8090',
  );

  final http.Client _http;
  final String baseUrl;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> _headers({String? token, bool json = false}) => {
    if (json) 'content-type': 'application/json',
    if (token != null) 'authorization': 'Bearer $token',
  };

  Future<dynamic> _send(http.Request request) async {
    http.Response response;
    try {
      final streamed = await _http.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw const ApiException.network('connection failed');
    }
    if (response.statusCode == 204) return null;
    final body = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final error = body is Map<String, dynamic> ? body['error'] : null;
      throw ApiException(
        statusCode: response.statusCode,
        code: error is Map ? (error['code'] as String? ?? 'unknown') : 'unknown',
        message: error is Map
            ? (error['message'] as String? ?? 'request failed')
            : 'request failed (${response.statusCode})',
      );
    }
    return body;
  }

  Future<dynamic> _request(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final request = http.Request(method, _uri(path));
    request.headers.addAll(_headers(token: token, json: body != null));
    if (body != null) request.body = jsonEncode(body);
    return _send(request);
  }

  Future<dynamic> get(String path, {String? token}) =>
      _request('GET', path, token: token);

  Future<dynamic> post(String path, {Object? body, String? token}) =>
      _request('POST', path, body: body ?? const {}, token: token);

  Future<dynamic> patch(String path, {required Object body, String? token}) =>
      _request('PATCH', path, body: body, token: token);

  Future<dynamic> delete(String path, {String? token}) =>
      _request('DELETE', path, token: token);

  Future<List<String>> uploadImages({required String token, required List<http.MultipartFile> files}) async {
    final request = http.MultipartRequest('POST', _uri('/api/uploads/images'))
      ..headers.addAll(_headers(token: token))
      ..files.addAll(files);
    final response = await http.Response.fromStream(await _http.send(request));
    final body = response.body.isEmpty ? null : jsonDecode(response.body);
    if (response.statusCode >= 400) {
      final error = body is Map<String, dynamic> ? body['error'] : null;
      throw ApiException(statusCode: response.statusCode,
        code: error is Map ? error['code'] as String? ?? 'unknown' : 'unknown',
        message: error is Map ? error['message'] as String? ?? 'request failed' : 'request failed');
    }
    if (body is! List) throw const ApiException.network('invalid upload response');
    return body.whereType<Map<String, dynamic>>().map((item) => item['url']).whereType<String>().toList();
  }

  String resolveUrl(String path) => Uri.parse(baseUrl).resolve(path).toString();

  /// GET a plain-text endpoint (e.g. /metrics Prometheus exposition).
  Future<String> getText(String path, {String? token}) async {
    final request = http.Request('GET', _uri(path));
    request.headers.addAll(_headers(token: token));
    http.Response response;
    try {
      final streamed = await _http.send(request);
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw const ApiException.network('connection failed');
    }
    if (response.statusCode >= 400) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'unknown',
        message: 'request failed (${response.statusCode})',
      );
    }
    return response.body;
  }

  /// GET /healthz — true when the server answers ok. Never throws.
  Future<bool> health() async {
    try {
      final body = await get('/healthz');
      return body is Map && body['status'] == 'ok';
    } on ApiException {
      return false;
    }
  }

  void close() => _http.close();
}