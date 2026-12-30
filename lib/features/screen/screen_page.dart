import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../audio/sound_player.dart';
import '../../sdui/sdui_view.dart';
import '../../state/room_store.dart';
import '../../state/session_store.dart';
import '../../theme/decorations.dart';
import '../../theme/palette.dart';
import '../../ws/messages.dart';
import '../../ws/ws_client.dart';
import '../host/round_modules.dart';
import '../room/join_qr.dart';
import '../room/room_shell.dart';

/// TV shell: big typography, garland + snow, lobby roster with the join
/// code, live round views, between-round leaderboard, final podium.
/// Read-only — the screen never sends actions.
class ScreenPage extends StatefulWidget {
  const ScreenPage({
    super.key,
    required this.apiClient,
    required this.store,
    required this.roomCode,
    this.clientFactory,
  });

  final ApiClient apiClient;
  final SessionStore store;
  final String roomCode;

  /// Test seam: build the WS client (fake server in tests).
  final WsClient Function()? clientFactory;

  @override
  State<ScreenPage> createState() => _ScreenPageState();
}

class _ScreenPageState extends State<ScreenPage> {
  late final WsClient _client =
      widget.clientFactory?.call() ??
      WsClient(
        baseUrl: widget.apiClient.baseUrl,
        roomCode: widget.roomCode,
        role: WsRole.screen,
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
    final reduceMotion = widget.store.reduceMotion;
    // TV scale: everything ~1.5x for couch distance.
    final tvTheme = theme.copyWith(
      textTheme: theme.textTheme.apply(fontSizeFactor: 1.5),
    );
    return Theme(
      data: tvTheme,
      child: Scaffold(
        body: Stack(
          children: [
            Snowfall(enabled: !reduceMotion, flakeCount: 80),
            SafeArea(
              child: Column(
                children: [
                  Garland(animated: !reduceMotion, bulbCount: 20),
                  ConnectionBanner(status: _room.connection),
                  _RoundBanner(room: _room),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(32),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: _body(tvTheme),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_room.roomClosed)
              Positioned.fill(
                child: RoomExitOverlay(
                  message: 'Ведущий закрыл комнату.',
                  onExit: () => Navigator.of(context).pop(),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(ThemeData theme) {
    final view = _room.view;
    if (view != null && _room.phase == RoomPhase.running) {
      return SduiRegistry.build(view, key: ValueKey(_room.viewSeq));
    }
    if (_room.phase == RoomPhase.finished ||
        (_room.phase == RoomPhase.running && _room.playlistDone)) {
      return Column(
        children: [
          Text(
            _room.phase == RoomPhase.finished
                ? '🎉 Итоги игры 🎉'
                : '🏆 Промежуточные итоги',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: theme.festive.gold,
            ),
          ),
          const SizedBox(height: 24),
          SduiRegistry.build({
            'type': 'leaderboard',
            'scores': [for (final s in _room.scores) s.toJson()],
          }),
        ],
      );
    }
    if (_room.phase == RoomPhase.running) {
      return const SizedBox.shrink();
    }
    // Lobby.
    return Column(
      children: [
        Text('🎄 FunnyGoon', style: theme.textTheme.displaySmall),
        const SizedBox(height: 16),
        Text(
          'Заходите с телефона и вводите код:',
          style: theme.textTheme.titleLarge?.copyWith(
            color: theme.festive.snowMuted,
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(
          widget.roomCode,
          style: theme.textTheme.displayLarge?.copyWith(
            color: theme.festive.gold,
            letterSpacing: 24,
          ),
        ),
        const SizedBox(height: 16),
        JoinQrCode(
          url: joinUrlFor(
            widget.roomCode,
            apiBaseUrl: widget.apiClient.baseUrl,
          ),
          size: 180,
        ),
        const SizedBox(height: 8),
        Text(
          'Или наведите камеру телефона на QR-код',
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.festive.snowMuted,
          ),
        ),
        const SizedBox(height: 24),
        if (_room.scores.isEmpty)
          Text(
            'Ждём первых гостей…',
            style: theme.textTheme.titleLarge?.copyWith(
              color: theme.festive.snowMuted,
            ),
          )
        else
          SduiRegistry.build({
            'type': 'player_list',
            'players': [
              for (final s in _room.scores)
                {
                  'id': s.playerId,
                  'name': s.name,
                  'emoji': s.emoji,
                  'is_active': s.isActive,
                },
            ],
          }),
      ],
    );
  }
}

/// Round index/total strip shown while a round is active.
class _RoundBanner extends StatelessWidget {
  const _RoundBanner({required this.room});

  final RoomStore room;

  @override
  Widget build(BuildContext context) {
    if (room.phase != RoomPhase.running || room.roundModule == null) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        'Раунд ${room.roundIndex ?? '?'} из ${room.totalRounds ?? '?'}'
        ' — ${room.roundTitle ?? roundModuleTitle(room.roundModule!)}',
        textAlign: TextAlign.center,
        style: theme.textTheme.titleLarge?.copyWith(
          color: theme.festive.iceBlue,
        ),
      ),
    );
  }
}
