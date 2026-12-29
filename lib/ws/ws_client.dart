import 'dart:async';
import 'dart:math' as math;

import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

enum WsConnectionStatus { connecting, connected, reconnecting, closed }

typedef ChannelFactory = WebSocketChannel Function(Uri uri);

/// One room connection for one role.
///
/// Handles heartbeat pings and exponential-backoff reconnects; the server
/// re-sends a `state` snapshot on every connect, so consumers rebuild from
/// messages alone. Fatal failures (bad token, unknown room) stop retrying —
/// the server rejects those before the upgrade.
class WsClient {
  WsClient({
    required this.baseUrl,
    required this.roomCode,
    required this.role,
    this.token,
    this.playerId,
    ChannelFactory? channelFactory,
    this.pingInterval = const Duration(seconds: 20),
    this.maxBackoff = const Duration(seconds: 30),
    math.Random? random,
  }) : _channelFactory = channelFactory ?? WebSocketChannel.connect,
       _random = random ?? math.Random();

  final String baseUrl;
  final String roomCode;
  final WsRole role;
  final String? token;
  final String? playerId;
  final Duration pingInterval;
  final Duration maxBackoff;

  final ChannelFactory _channelFactory;
  final math.Random _random;
  final _messages = StreamController<ServerMessage>.broadcast();
  final _status = StreamController<WsConnectionStatus>.broadcast();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  int _attempt = 0;
  bool _disposed = false;
  WsConnectionStatus _current = WsConnectionStatus.closed;

  Stream<ServerMessage> get messages => _messages.stream;
  Stream<WsConnectionStatus> get statusChanges => _status.stream;
  WsConnectionStatus get status => _current;

  Uri get uri {
    final base = Uri.parse(baseUrl);
    final scheme = switch (base.scheme) {
      'https' || 'wss' => 'wss',
      _ => 'ws',
    };
    return base.replace(
      scheme: scheme,
      path: '${base.path}/ws/$roomCode',
      queryParameters: {
        'role': role.name,
        'token': ?token,
        'player_id': ?playerId,
      },
    );
  }

  void connect() {
    if (_disposed) return;
    _reconnectTimer?.cancel();
    _setStatus(
      _attempt == 0
          ? WsConnectionStatus.connecting
          : WsConnectionStatus.reconnecting,
    );
    final WebSocketChannel channel;
    try {
      channel = _channelFactory(uri);
    } catch (_) {
      _scheduleReconnect();
      return;
    }
    _channel = channel;
    var settled = false;
    void onReady() {
      if (settled || _disposed || _channel != channel) return;
      settled = true;
      _attempt = 0;
      _setStatus(WsConnectionStatus.connected);
      _startPing();
    }

    void onRejected() {
      if (settled || _disposed || _channel != channel) return;
      settled = true;
      // The upgrade was rejected (bad token / unknown room): retrying
      // with the same credentials cannot succeed.
      _teardownChannel();
      _setStatus(WsConnectionStatus.closed);
    }

    _subscription = channel.stream.listen(
      _onData,
      onError: (Object _) => settled ? _onDisconnected() : onRejected(),
      onDone: () => settled ? _onDisconnected() : onRejected(),
      cancelOnError: true,
    );
    channel.ready
        .then((_) => onReady())
        .catchError((Object _) => onRejected());
  }

  void send(ClientMessage message) {
    final channel = _channel;
    if (_current != WsConnectionStatus.connected || channel == null) return;
    try {
      channel.sink.add(message.encode());
    } catch (_) {
      _onDisconnected();
    }
  }

  Future<void> close() async {
    _disposed = true;
    _reconnectTimer?.cancel();
    _pingTimer?.cancel();
    _teardownChannel();
    _setStatus(WsConnectionStatus.closed);
    await _messages.close();
    await _status.close();
  }

  void _onData(dynamic raw) {
    if (raw is! String) return;
    final message = ServerMessage.decode(raw);
    if (!_messages.isClosed) _messages.add(message);
  }

  void _onDisconnected() {
    if (_disposed || _channel == null) return;
    _teardownChannel();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _attempt++;
    _setStatus(WsConnectionStatus.reconnecting);
    final cappedMs = math.min(
      maxBackoff.inMilliseconds,
      500 * math.pow(2, _attempt - 1).toInt(),
    );
    final jitteredMs = cappedMs ~/ 2 + _random.nextInt(cappedMs ~/ 2 + 1);
    _reconnectTimer = Timer(Duration(milliseconds: jitteredMs), connect);
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(pingInterval, (_) {
      send(const PingMessage());
    });
  }

  void _teardownChannel() {
    _pingTimer?.cancel();
    _pingTimer = null;
    final subscription = _subscription;
    _subscription = null;
    final channel = _channel;
    _channel = null;
    unawaited(subscription?.cancel());
    unawaited(channel?.sink.close());
  }

  void _setStatus(WsConnectionStatus next) {
    if (_current == next) return;
    _current = next;
    if (!_status.isClosed) _status.add(next);
  }
}
