import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../audio/sound_player.dart';
import '../../sdui/sdui_view.dart';
import '../../state/room_store.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import '../../ws/messages.dart';
import '../../ws/ws_client.dart';
import '../room/room_shell.dart';

/// Phone controller: renders the SDUI view addressed to this player and
/// forwards interactions as `player_action`. Reconnects with the persisted
/// identity after a lock/kill; exits on kick or room close.
class PlayerRoomPage extends StatefulWidget {
  const PlayerRoomPage({
    super.key,
    required this.apiClient,
    required this.store,
    required this.identity,
    this.clientFactory,
  });

  final ApiClient apiClient;
  final SessionStore store;
  final PlayerIdentity identity;

  /// Test seam: build the WS client (fake server in tests).
  final WsClient Function()? clientFactory;

  @override
  State<PlayerRoomPage> createState() => _PlayerRoomPageState();
}

class _PlayerRoomPageState extends State<PlayerRoomPage> {
  late final WsClient _client =
      widget.clientFactory?.call() ??
      WsClient(
        baseUrl: widget.apiClient.baseUrl,
        roomCode: widget.identity.roomCode,
        role: WsRole.player,
        token: widget.identity.reconnectToken,
        playerId: widget.identity.playerId,
      );
  late final RoomStore _room = RoomStore(_client);
  late final SoundPlayer _sounds = SoundPlayer(
    room: _room,
    settings: widget.store,
  );
  RoomErrorListener? _errors;

  @override
  void initState() {
    super.initState();
    _room.addListener(_onRoomChanged);
    _room.connect();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _errors ??= RoomErrorListener(_room, ScaffoldMessenger.of(context));
  }

  void _onRoomChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _exit() async {
    await widget.store.clearPlayerIdentity();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _errors?.dispose();
    _sounds.dispose();
    _room.removeListener(_onRoomChanged);
    _room.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final identity = widget.identity;
    final ownScore = _room.scores
        .where((entry) => entry.playerId == identity.playerId)
        .firstOrNull;
    final otherScores = _room.scores
        .where((entry) => entry.playerId != identity.playerId)
        .toList();
    final terminal = _room.kicked
        ? 'Вас выгнали из комнаты.'
        : _room.roomClosed
        ? 'Ведущий закрыл комнату.'
        : null;
    return Scaffold(
      appBar: AppBar(title: Text('Комната ${identity.roomCode}')),
      body: Stack(
        children: [
          Column(
            children: [
              ConnectionBanner(status: _room.connection),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            ownScore?.emoji ?? identity.emoji,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displaySmall,
                          ),
                          Text(
                            ownScore?.name ?? identity.name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineMedium,
                          ),
                          Text(
                            'Счёт: ${ownScore?.score ?? '—'}',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: theme.festive.gold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _body(theme),
                          if (otherScores.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            SduiRegistry.build({
                              'type': 'leaderboard',
                              'scores': [
                                for (final s in otherScores) s.toJson(),
                              ],
                            }),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (terminal != null)
            Positioned.fill(
              child: RoomExitOverlay(message: terminal, onExit: _exit),
            ),
        ],
      ),
    );
  }

  Widget _body(ThemeData theme) {
    final view = _room.view;
    if (view != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_room.roundModule != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Раунд ${_room.roundIndex ?? '?'} из ${_room.totalRounds ?? '?'}',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.festive.snowMuted,
                ),
              ),
            ),
          SduiRegistry.build(
            view,
            key: ValueKey(_room.viewSeq),
            onAction: _room.sendPlayerAction,
          ),
        ],
      );
    }
    final (emoji, message) = switch (_room.phase) {
      RoomPhase.lobby => (
        '🎄',
        'Вы в комнате!\nЖдём, пока ведущий начнёт игру…',
      ),
      RoomPhase.running => (
        '⛄',
        _room.playlistDone
            ? 'Все раунды сыграны!\nСмотрите итоги на большом экране.'
            : 'Смотрите на большой экран —\nваше задание появится здесь.',
      ),
      RoomPhase.finished => (
        '🎉',
        'Игра завершена!\nИтоги — на большом экране.',
      ),
    };
    return Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 56)),
        const SizedBox(height: 16),
        Text(
          message,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.festive.snowMuted,
          ),
        ),
      ],
    );
  }
}
