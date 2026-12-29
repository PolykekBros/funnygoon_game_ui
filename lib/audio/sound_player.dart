import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

import '../state/room_store.dart';
import '../state/session_store.dart';

/// Plays the six bundled effects on server `sound` events.
///
/// Placeholder tones for now (assets/sounds/*.mp3); swap files without
/// touching code. Honors [SessionStore.soundEnabled] and never throws —
/// audio failures must not break the game UI.
class SoundPlayer {
  SoundPlayer({
    required this._room,
    required this._settings,
    AudioPlayer? player,
  }) : _player = player ?? AudioPlayer() {
    // Creation fails where no audio platform exists (tests, unsupported
    // hosts); consume the error so it never becomes an unhandled async one.
    // ignore: invalid_use_of_visible_for_testing_member
    unawaited(_player.creatingCompleter.future.then((_) {}, onError: (_) {}));
    _lastSeq = _room.soundSeq;
    _room.addListener(_onRoomChanged);
  }

  static const knownSounds = {'tick', 'fail', 'win', 'reveal', 'story', 'timeout'};

  final RoomStore _room;
  final SessionStore _settings;
  final AudioPlayer _player;
  int _lastSeq = 0;

  void _onRoomChanged() {
    if (_room.soundSeq == _lastSeq) return;
    _lastSeq = _room.soundSeq;
    final name = _room.pendingSound;
    if (name == null || !_settings.soundEnabled) return;
    if (!knownSounds.contains(name)) return;
    unawaited(_play(name));
  }

  Future<void> _play(String name) async {
    try {
      await _player.stop();
      await _player.play(AssetSource('sounds/$name.mp3'));
    } catch (_) {
      // Audio is best-effort.
    }
  }

  void dispose() {
    _room.removeListener(_onRoomChanged);
    unawaited(_player.dispose().then((_) {}, onError: (Object _) {}));
  }
}
