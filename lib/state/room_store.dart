import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/models.dart';
import '../ws/messages.dart';
import '../ws/ws_client.dart';

enum RoomPhase { lobby, running, finished }

/// Live room state for one connected role, rebuilt purely from WS messages.
///
/// The client holds no game logic: views arrive ready-to-render and countdown
/// values are cosmetic — the server owns all timing and scoring.
class RoomStore extends ChangeNotifier {
  RoomStore(this._client) {
    _messageSub = _client.messages.listen(_onMessage);
    _statusSub = _client.statusChanges.listen(_onStatus);
    _connection = _client.status;
  }

  final WsClient _client;
  late final StreamSubscription<ServerMessage> _messageSub;
  late final StreamSubscription<WsConnectionStatus> _statusSub;

  WsConnectionStatus _connection = WsConnectionStatus.closed;
  RoomPhase _phase = RoomPhase.lobby;
  Map<String, dynamic>? _view;
  List<ScoreEntry> _scores = const [];
  String? _roundModule;
  int? _roundIndex;
  int? _totalRounds;
  int? _timerSeconds;
  String? _lastError;
  bool _kicked = false;
  bool _roomClosed = false;
  bool _playlistDone = false;
  String? _pendingSound;
  int _soundSeq = 0;
  int _viewSeq = 0;

  WsConnectionStatus get connection => _connection;
  RoomPhase get phase => _phase;

  /// SDUI view for my role; `null` between rounds / before first render.
  Map<String, dynamic>? get view => _view;

  /// Bumped on every render so widgets reset per-view state (input text etc).
  int get viewSeq => _viewSeq;

  List<ScoreEntry> get scores => _scores;
  String? get roundModule => _roundModule;
  int? get roundIndex => _roundIndex;
  int? get totalRounds => _totalRounds;
  int? get timerSeconds => _timerSeconds;
  String? get lastError => _lastError;
  bool get kicked => _kicked;

  /// Host aborted the room — clients must exit to landing.
  bool get roomClosed => _roomClosed;

  /// `round.completed`: playlist exhausted, host should finish the game.
  bool get playlistDone => _playlistDone;

  /// Latest sound effect name + sequence, consumed by the sound player.
  String? get pendingSound => _pendingSound;
  int get soundSeq => _soundSeq;

  void connect() => _client.connect();

  void sendPlayerAction(Map<String, dynamic> payload) =>
      _client.send(PlayerActionMessage(payload));

  void sendHostAction(String action, [Map<String, dynamic> payload = const {}]) =>
      _client.send(HostActionMessage(action, payload));

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    notifyListeners();
  }

  void _onStatus(WsConnectionStatus status) {
    _connection = status;
    notifyListeners();
  }

  void _onMessage(ServerMessage message) {
    switch (message) {
      case StateMessage(:final view):
        _applySnapshot(view);
      case RenderMessage(:final view):
        _setView(view);
      case ScoresMessage(:final scores):
        _scores = scores;
      case RoundMessage(:final event, :final module, :final index, :final total):
        _applyRound(event, module, index, total);
      case TimerMessage(:final seconds):
        _timerSeconds = seconds;
      case SoundMessage(:final name):
        _pendingSound = name;
        _soundSeq++;
      case ErrorMessage(:final message):
        _lastError = message;
        if (message.contains('kicked')) _kicked = true;
        if (message.contains('room closed')) _roomClosed = true;
      case PongMessage():
        return;
      case UnknownServerMessage():
        return;
    }
    notifyListeners();
  }

  void _applySnapshot(Map<String, dynamic> view) {
    _phase = switch (view['status']) {
      'running' => RoomPhase.running,
      'finished' => RoomPhase.finished,
      _ => RoomPhase.lobby,
    };
    _scores = ((view['scores'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(ScoreEntry.fromJson)
        .toList();
    _roundModule = view['module'] as String?;
    _roundIndex = (view['round_index'] as num?)?.toInt();
    _totalRounds = (view['total_rounds'] as num?)?.toInt();
    _timerSeconds = null;
    // Running snapshot without a module = between rounds / playlist done.
    _playlistDone = _phase == RoomPhase.running && _roundModule == null;
    _setView(view['view'] as Map<String, dynamic>?);
  }

  void _applyRound(String event, String? module, int? index, int? total) {
    switch (event) {
      case 'started':
        _phase = RoomPhase.running;
        _playlistDone = false;
        _roundModule = module;
        _roundIndex = index;
        _totalRounds = total;
        _timerSeconds = null;
      case 'completed':
        // Playlist exhausted: leaderboard stays until the host finishes.
        _playlistDone = true;
        _roundModule = null;
        _timerSeconds = null;
      case 'finished':
        _phase = RoomPhase.finished;
        _playlistDone = false;
        _roundModule = null;
        _timerSeconds = null;
    }
  }

  void _setView(Map<String, dynamic>? view) {
    _view = view;
    _viewSeq++;
  }

  @override
  void dispose() {
    unawaited(_messageSub.cancel());
    unawaited(_statusSub.cancel());
    unawaited(_client.close());
    super.dispose();
  }
}
