/// REST models mirroring `funnygoon-game-api/src/models.rs` JSON.
library;

class Host {
  const Host({
    required this.id,
    required this.displayName,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final DateTime createdAt;

  factory Host.fromJson(Map<String, dynamic> json) => Host(
    id: json['id'] as String,
    displayName: json['display_name'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}

/// One step of a game's round playlist.
class RoundSpec {
  const RoundSpec({required this.module, this.config = const {}});

  final String module;
  final Map<String, dynamic> config;

  factory RoundSpec.fromJson(Map<String, dynamic> json) => RoundSpec(
    module: json['module'] as String,
    config: (json['config'] as Map<String, dynamic>?) ?? const {},
  );

  Map<String, dynamic> toJson() => {'module': module, 'config': config};
}

class Game {
  const Game({
    required this.id,
    required this.slug,
    required this.title,
    required this.description,
    required this.rounds,
    required this.isPublic,
    this.ownerHostId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String slug;
  final String title;
  final String description;
  final List<RoundSpec> rounds;
  final bool isPublic;
  final String? ownerHostId;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory Game.fromJson(Map<String, dynamic> json) => Game(
    id: json['id'] as String,
    slug: json['slug'] as String,
    title: json['title'] as String,
    description: (json['description'] as String?) ?? '',
    rounds: ((json['rounds'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(RoundSpec.fromJson)
        .toList(),
    isPublic: (json['is_public'] as bool?) ?? false,
    ownerHostId: json['owner_host_id'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    updatedAt: DateTime.parse(json['updated_at'] as String),
  );
}

enum SessionStatus { lobby, running, finished, aborted }

SessionStatus sessionStatusFrom(String value) => switch (value) {
  'lobby' => SessionStatus.lobby,
  'running' => SessionStatus.running,
  'finished' => SessionStatus.finished,
  'aborted' => SessionStatus.aborted,
  _ => SessionStatus.lobby,
};

class Session {
  const Session({
    required this.id,
    this.gameId,
    required this.hostId,
    required this.roomCode,
    required this.status,
    required this.state,
    required this.createdAt,
    this.finishedAt,
  });

  final String id;
  final String? gameId;
  final String hostId;
  final String roomCode;
  final SessionStatus status;
  final Map<String, dynamic> state;
  final DateTime createdAt;
  final DateTime? finishedAt;

  factory Session.fromJson(Map<String, dynamic> json) => Session(
    id: json['id'] as String,
    gameId: json['game_id'] as String?,
    hostId: json['host_id'] as String,
    roomCode: json['room_code'] as String,
    status: sessionStatusFrom(json['status'] as String),
    state: (json['state'] as Map<String, dynamic>?) ?? const {},
    createdAt: DateTime.parse(json['created_at'] as String),
    finishedAt: json['finished_at'] == null
        ? null
        : DateTime.parse(json['finished_at'] as String),
  );
}

class Player {
  const Player({
    required this.id,
    required this.sessionId,
    required this.name,
    required this.emoji,
    required this.score,
    required this.isActive,
    required this.joinedAt,
  });

  final String id;
  final String sessionId;
  final String name;
  final String emoji;
  final int score;
  final bool isActive;
  final DateTime joinedAt;

  factory Player.fromJson(Map<String, dynamic> json) => Player(
    id: json['id'] as String,
    sessionId: json['session_id'] as String,
    name: json['name'] as String,
    emoji: json['emoji'] as String,
    score: (json['score'] as num).toInt(),
    isActive: (json['is_active'] as bool?) ?? true,
    joinedAt: DateTime.parse(json['joined_at'] as String),
  );
}

/// Live score entry from WS `scores` / lobby snapshots.
class ScoreEntry {
  const ScoreEntry({
    required this.playerId,
    required this.name,
    required this.emoji,
    required this.score,
    required this.isActive,
  });

  final String playerId;
  final String name;
  final String emoji;
  final int score;
  final bool isActive;

  factory ScoreEntry.fromJson(Map<String, dynamic> json) => ScoreEntry(
    playerId: json['player_id'] as String,
    name: json['name'] as String,
    emoji: (json['emoji'] as String?) ?? '🙂',
    score: (json['score'] as num).toInt(),
    isActive: (json['is_active'] as bool?) ?? true,
  );

  Map<String, dynamic> toJson() => {
    'player_id': playerId,
    'name': name,
    'emoji': emoji,
    'score': score,
    'is_active': isActive,
  };
}

/// Result of `POST /api/sessions/{code}/join`.
class JoinResult {
  const JoinResult({
    required this.player,
    required this.reconnectToken,
    required this.sessionId,
  });

  final Player player;
  final String reconnectToken;
  final String sessionId;

  factory JoinResult.fromJson(Map<String, dynamic> json) => JoinResult(
    player: Player.fromJson(json['player'] as Map<String, dynamic>),
    reconnectToken: json['reconnect_token'] as String,
    sessionId: json['session_id'] as String,
  );
}