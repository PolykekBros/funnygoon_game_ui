import 'dart:convert';
import 'dart:io';

/// Minimal fake room server for widget/integration tests: sends a snapshot
/// on connect, echoes pings, records client frames, can drop connections.
class FakeWsServer {
  late HttpServer _server;
  final connections = <WebSocket>[];
  final received = <Map<String, dynamic>>[];
  int connectCount = 0;
  bool rejectUpgrade = false;
  Map<String, String> lastQuery = const {};
  Map<String, dynamic> snapshot = {
    'type': 'state',
    'role': 'player',
    'view': {'status': 'lobby', 'scores': <Object>[]},
  };

  String get baseUrl => 'http://127.0.0.1:${_server.port}';

  Future<void> start() async {
    _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server.listen((request) async {
      if (rejectUpgrade || !WebSocketTransformer.isUpgradeRequest(request)) {
        request.response.statusCode = HttpStatus.unauthorized;
        await request.response.close();
        return;
      }
      connectCount++;
      lastQuery = request.uri.queryParameters;
      final socket = await WebSocketTransformer.upgrade(request);
      connections.add(socket);
      socket.add(jsonEncode(snapshot));
      socket.listen(
        (raw) {
          if (raw is! String) return;
          final message = jsonDecode(raw) as Map<String, dynamic>;
          received.add(message);
          if (message['type'] == 'ping') {
            socket.add('{"type":"pong"}');
          }
        },
        onDone: () => connections.remove(socket),
        onError: (Object _) => connections.remove(socket),
      );
    });
  }

  void broadcast(Map<String, dynamic> message) {
    for (final socket in connections) {
      socket.add(jsonEncode(message));
    }
  }

  Future<void> dropAll() async {
    for (final socket in List.of(connections)) {
      await socket.close();
    }
    connections.clear();
  }

  Future<void> stop() async {
    await dropAll();
    await _server.close(force: true);
  }
}

Map<String, dynamic> scoreJson({
  String id = 'p1',
  String name = 'Аня',
  String emoji = '🦊',
  int score = 0,
  bool isActive = true,
}) => {
  'player_id': id,
  'name': name,
  'emoji': emoji,
  'score': score,
  'is_active': isActive,
};

Map<String, dynamic> lobbySnapshot({
  String role = 'host',
  List<Map<String, dynamic>> scores = const [],
}) => {
  'type': 'state',
  'role': role,
  'view': {'status': 'lobby', 'scores': scores},
};

Map<String, dynamic> runningSnapshot({
  String role = 'host',
  String module = 'funniest_answer',
  String? title,
  int index = 1,
  int total = 2,
  List<Map<String, dynamic>> scores = const [],
  Map<String, dynamic>? view,
}) => {
  'type': 'state',
  'role': role,
  'view': {
    'status': 'running',
    'round_index': index,
    'total_rounds': total,
    'module': module,
    'title': title,
    'scores': scores,
    'view': view,
  },
};
