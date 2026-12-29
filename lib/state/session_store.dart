import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../api/models.dart';

/// Persisted identity + settings. Live room state lives elsewhere (Stage 3).
class SessionStore extends ChangeNotifier {
  SessionStore(this._prefs);

  static const _kHostToken = 'host_token';
  static const _kHostProfile = 'host_profile';
  static const _kPlayerIdentity = 'player_identity';
  static const _kSoundEnabled = 'sound_enabled';
  static const _kReduceMotion = 'reduce_motion';

  final SharedPreferences _prefs;

  String? get hostToken => _prefs.getString(_kHostToken);

  Host? get hostProfile {
    final raw = _prefs.getString(_kHostProfile);
    if (raw == null) return null;
    return Host.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  bool get isHostLoggedIn => hostToken != null;

  PlayerIdentity? get playerIdentity {
    final raw = _prefs.getString(_kPlayerIdentity);
    if (raw == null) return null;
    return PlayerIdentity.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  bool get soundEnabled => _prefs.getBool(_kSoundEnabled) ?? true;
  bool get reduceMotion => _prefs.getBool(_kReduceMotion) ?? false;

  Future<void> saveHost({required String token, required Host profile}) async {
    await _prefs.setString(_kHostToken, token);
    await _prefs.setString(
      _kHostProfile,
      jsonEncode({
        'id': profile.id,
        'display_name': profile.displayName,
        'created_at': profile.createdAt.toIso8601String(),
      }),
    );
    notifyListeners();
  }

  Future<void> clearHost() async {
    await _prefs.remove(_kHostToken);
    await _prefs.remove(_kHostProfile);
    notifyListeners();
  }

  Future<void> savePlayerIdentity(PlayerIdentity identity) async {
    await _prefs.setString(_kPlayerIdentity, jsonEncode(identity.toJson()));
    notifyListeners();
  }

  Future<void> clearPlayerIdentity() async {
    await _prefs.remove(_kPlayerIdentity);
    notifyListeners();
  }

  Future<void> setSoundEnabled(bool value) async {
    await _prefs.setBool(_kSoundEnabled, value);
    notifyListeners();
  }

  Future<void> setReduceMotion(bool value) async {
    await _prefs.setBool(_kReduceMotion, value);
    notifyListeners();
  }
}

/// Everything a phone needs to rejoin after a screen lock or app restart.
class PlayerIdentity {
  const PlayerIdentity({
    required this.roomCode,
    required this.playerId,
    required this.reconnectToken,
    required this.name,
    required this.emoji,
  });

  final String roomCode;
  final String playerId;
  final String reconnectToken;
  final String name;
  final String emoji;

  factory PlayerIdentity.fromJson(Map<String, dynamic> json) => PlayerIdentity(
    roomCode: json['room_code'] as String,
    playerId: json['player_id'] as String,
    reconnectToken: json['reconnect_token'] as String,
    name: json['name'] as String,
    emoji: json['emoji'] as String,
  );

  Map<String, dynamic> toJson() => {
    'room_code': roomCode,
    'player_id': playerId,
    'reconnect_token': reconnectToken,
    'name': name,
    'emoji': emoji,
  };
}