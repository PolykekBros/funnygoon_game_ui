/// Sealed models for the WebSocket protocol.
/// See funnygoon-game-api/docs/protocol.md.
library;

import 'dart:convert';

import '../api/models.dart';

enum WsRole { screen, host, player }

/// Client → server messages (tagged by `type`, snake_case on the wire).
sealed class ClientMessage {
  const ClientMessage();

  Map<String, dynamic> toJson();

  String encode() => jsonEncode(toJson());
}

class PlayerActionMessage extends ClientMessage {
  const PlayerActionMessage(this.payload);

  final Map<String, dynamic> payload;

  @override
  Map<String, dynamic> toJson() => {'type': 'player_action', 'payload': payload};
}

class HostActionMessage extends ClientMessage {
  const HostActionMessage(this.action, [this.payload = const {}]);

  final String action;
  final Map<String, dynamic> payload;

  @override
  Map<String, dynamic> toJson() => {
    'type': 'host_action',
    'action': action,
    'payload': payload,
  };
}

class PingMessage extends ClientMessage {
  const PingMessage();

  @override
  Map<String, dynamic> toJson() => {'type': 'ping'};
}

/// Server → client messages. Unknown types become [UnknownServerMessage]
/// so a newer backend never crashes an older client.
sealed class ServerMessage {
  const ServerMessage();

  static ServerMessage fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'state':
        return StateMessage(
          role: _roleFrom(json['role'] as String?),
          view: (json['view'] as Map<String, dynamic>?) ?? const {},
        );
      case 'render':
        return RenderMessage(
          target: _roleFrom(json['target'] as String?),
          view: (json['view'] as Map<String, dynamic>?) ?? const {},
        );
      case 'scores':
        return ScoresMessage(
          scores: ((json['scores'] as List?) ?? const [])
              .whereType<Map<String, dynamic>>()
              .map(ScoreEntry.fromJson)
              .toList(),
        );
      case 'round':
        return RoundMessage(
          event: json['event'] as String? ?? '',
          module: json['module'] as String?,
          index: (json['index'] as num?)?.toInt(),
          total: (json['total'] as num?)?.toInt(),
        );
      case 'timer':
        return TimerMessage(seconds: (json['seconds'] as num?)?.toInt() ?? 0);
      case 'sound':
        return SoundMessage(name: json['name'] as String? ?? '');
      case 'error':
        return ErrorMessage(message: json['message'] as String? ?? '');
      case 'pong':
        return const PongMessage();
      default:
        return UnknownServerMessage(type: json['type'] as String? ?? '');
    }
  }

  static ServerMessage decode(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      return const UnknownServerMessage(type: '');
    }
    if (decoded is! Map<String, dynamic>) {
      return const UnknownServerMessage(type: '');
    }
    return fromJson(decoded);
  }

  static WsRole _roleFrom(String? value) => switch (value) {
    'host' => WsRole.host,
    'player' => WsRole.player,
    _ => WsRole.screen,
  };
}

/// Snapshot sent right after connect; rebuilds the whole UI for my role.
class StateMessage extends ServerMessage {
  const StateMessage({required this.role, required this.view});

  final WsRole role;
  final Map<String, dynamic> view;
}

/// New SDUI view for an audience (server already filtered by role).
class RenderMessage extends ServerMessage {
  const RenderMessage({required this.target, required this.view});

  final WsRole target;
  final Map<String, dynamic> view;
}

class ScoresMessage extends ServerMessage {
  const ScoresMessage({required this.scores});

  final List<ScoreEntry> scores;
}

/// Round lifecycle: `started` / `completed` (playlist done) / `finished`.
class RoundMessage extends ServerMessage {
  const RoundMessage({required this.event, this.module, this.index, this.total});

  final String event;
  final String? module;
  final int? index;
  final int? total;
}

class TimerMessage extends ServerMessage {
  const TimerMessage({required this.seconds});

  final int seconds;
}

class SoundMessage extends ServerMessage {
  const SoundMessage({required this.name});

  final String name;
}

/// Also used for targeted kicks ("kicked by host").
class ErrorMessage extends ServerMessage {
  const ErrorMessage({required this.message});

  final String message;
}

class PongMessage extends ServerMessage {
  const PongMessage();
}

class UnknownServerMessage extends ServerMessage {
  const UnknownServerMessage({required this.type});

  final String type;
}
