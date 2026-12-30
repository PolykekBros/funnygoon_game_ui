import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/models.dart';
import '../../api/sessions_api.dart';
import '../../audio/sound_player.dart';
import '../../sdui/sdui_view.dart';
import '../../state/room_store.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import '../../ws/messages.dart';
import '../../ws/ws_client.dart';
import '../room/join_qr.dart';
import '../room/room_shell.dart';

/// Opens a room on entry, then runs the live host remote: shareable code,
/// WS-driven roster, round control (`button_grid` ids forwarded verbatim),
/// manual score/kick and the finish flow.
class RoomPage extends StatefulWidget {
  const RoomPage({
    super.key,
    required this.apiClient,
    required this.store,
    this.gameId,
    this.gameTitle,
    this.clientFactory,
  });

  final ApiClient apiClient;
  final SessionStore store;
  final String? gameId;
  final String? gameTitle;

  /// Test seam: build the host WS client for [roomCode] (fake server).
  final WsClient Function(String roomCode)? clientFactory;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late final SessionsApi _api = SessionsApi(widget.apiClient);

  Session? _session;
  String? _fatalError;
  String? _actionError;
  bool _busy = false;

  RoomStore? _room;
  SoundPlayer? _sounds;
  RoomErrorListener? _errors;

  String? get _token => widget.store.hostToken;

  @override
  void initState() {
    super.initState();
    _openRoom();
  }

  @override
  void dispose() {
    _teardownRoom();
    super.dispose();
  }

  void _teardownRoom() {
    _errors?.dispose();
    _errors = null;
    _sounds?.dispose();
    _sounds = null;
    final room = _room;
    _room = null;
    room?.removeListener(_onRoomChanged);
    room?.dispose();
  }

  Future<void> _openRoom() async {
    final token = _token;
    if (token == null) {
      setState(() => _fatalError = 'Нужен вход ведущего.');
      return;
    }
    try {
      final session = await _api.create(token: token, gameId: widget.gameId);
      if (!mounted) return;
      setState(() => _session = session);
      _connectRoom(session.roomCode, token);
    } on ApiException catch (e) {
      if (mounted) setState(() => _fatalError = e.userMessage);
    }
  }

  void _connectRoom(String code, String token) {
    _teardownRoom();
    final client =
        widget.clientFactory?.call(code) ??
        WsClient(
          baseUrl: widget.apiClient.baseUrl,
          roomCode: code,
          role: WsRole.host,
          token: token,
        );
    final room = RoomStore(client);
    room.addListener(_onRoomChanged);
    _room = room;
    _sounds = SoundPlayer(room: room, settings: widget.store);
    _errors = RoomErrorListener(room, ScaffoldMessenger.of(context));
    room.connect();
  }

  void _onRoomChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _actionError = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _actionError = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _start() async {
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(() async {
      final updated = await _api.start(session.roomCode, token: token);
      if (mounted) setState(() => _session = updated);
    });
  }

  Future<void> _finish() async {
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(() async {
      final updated = await _api.finish(session.roomCode, token: token);
      if (mounted) setState(() => _session = updated);
    });
  }

  Future<void> _abort() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Закрыть комнату?'),
        content: const Text(
          'Комната будет распущена, игра не сохранится в истории как завершённая.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    try {
      await _api.abort(session.roomCode, token: token);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _actionError = e.userMessage);
    }
  }

  Future<void> _kick(ScoreEntry player) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Выгнать ${player.name}?'),
        content: const Text('Игрок потеряет доступ к комнате.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Выгнать'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(
      () => _api.kick(session.roomCode, player.playerId, token: token),
    );
  }

  Future<void> _adjustScore(ScoreEntry player, int delta) async {
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(
      () => _api.adjustScore(
        session.roomCode,
        player.playerId,
        token: token,
        delta: delta,
      ),
    );
  }

  Future<void> _adjustScoreByAmount(ScoreEntry player) async {
    final controller = TextEditingController();
    final value = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Изменить счёт: ${player.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          decoration: const InputDecoration(
            labelText: 'Изменение баллов',
            hintText: 'Например, 250 или -100',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(int.tryParse(controller.text.trim())),
            child: const Text('Применить'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value != null && value != 0) await _adjustScore(player, value);
  }

  void _copyCode() {
    final code = _session?.roomCode;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Код комнаты скопирован')));
  }

  /// Host `button_grid` ids are protocol actions — forward verbatim.
  /// Host `text_input` (betting resolve) submits `resolve {text}`.
  void _onHostViewAction(Map<String, dynamic> payload) {
    final room = _room;
    if (room == null) return;
    final choice = payload['choice'];
    if (choice is String) {
      room.sendHostAction(choice);
      return;
    }
    final text = payload['text'];
    if (text is String) room.sendHostAction('resolve', {'text': text});
  }

  SessionStatus get _status {
    final room = _room;
    if (room != null) {
      return switch (room.phase) {
        RoomPhase.lobby => SessionStatus.lobby,
        RoomPhase.running => SessionStatus.running,
        RoomPhase.finished => SessionStatus.finished,
      };
    }
    return _session?.status ?? SessionStatus.lobby;
  }

  List<ScoreEntry> get _players =>
      (_room?.scores ?? const []).where((p) => p.isActive).toList();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = _session;
    final room = _room;
    final status = _status;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.gameTitle ?? 'Свободное лобби'),
        actions: [
          if (session != null)
            IconButton(
              tooltip: 'Закрыть комнату',
              onPressed: _busy ? null : _abort,
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      body: _fatalError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  _fatalError!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            )
          : session == null
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Column(
                  children: [
                    if (room != null) ConnectionBanner(status: room.connection),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 560),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _RoomCodeCard(
                                  code: session.roomCode,
                                  joinUrl: joinUrlFor(
                                    session.roomCode,
                                    apiBaseUrl: widget.apiClient.baseUrl,
                                  ),
                                  onCopy: _copyCode,
                                ),
                                const SizedBox(height: 16),
                                _StatusBanner(status: status),
                                if (status == SessionStatus.running &&
                                    room != null) ...[
                                  const SizedBox(height: 16),
                                  _HostRemotePanel(
                                    room: room,
                                    onAction: _onHostViewAction,
                                  ),
                                ],
                                const SizedBox(height: 16),
                                Text(
                                  'Игроки (${_players.length}/12)',
                                  style: theme.textTheme.titleLarge,
                                ),
                                if (_players.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 24,
                                    ),
                                    child: Text(
                                      'Пока никто не зашёл.\nПродиктуйте гостям код комнаты 🎄',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: theme.festive.snowMuted,
                                          ),
                                    ),
                                  )
                                else
                                  for (final player in _players)
                                    _PlayerTile(
                                      player: player,
                                      busy: _busy,
                                      onPlus: () => _adjustScore(player, 100),
                                      onMinus: () => _adjustScore(player, -100),
                                      onCustomScore: () =>
                                          _adjustScoreByAmount(player),
                                      onKick: () => _kick(player),
                                    ),
                                if (_actionError != null) ...[
                                  const SizedBox(height: 12),
                                  Text(
                                    _actionError!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 16),
                                if (status == SessionStatus.lobby)
                                  FilledButton.icon(
                                    onPressed: _busy ? null : _start,
                                    icon: const Icon(Icons.play_arrow),
                                    label: const Text('Начать игру'),
                                  )
                                else if (status == SessionStatus.running)
                                  FilledButton.icon(
                                    onPressed: _busy ? null : _finish,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppPalette.firGreen,
                                    ),
                                    icon: const Icon(Icons.flag),
                                    label: Text(
                                      room?.playlistDone ?? false
                                          ? 'Завершить игру и показать итоги'
                                          : 'Завершить игру',
                                    ),
                                  ),
                                if (room?.playlistDone ?? false) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    'Все раунды сыграны — завершите игру, '
                                    'чтобы сохранить итоги.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.festive.gold,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (room?.roomClosed ?? false)
                  Positioned.fill(
                    child: RoomExitOverlay(
                      message: 'Комната закрыта.',
                      onExit: () => Navigator.of(context).pop(),
                    ),
                  ),
              ],
            ),
    );
  }
}

/// Live round control: renders the host SDUI view and forwards actions.
class _HostRemotePanel extends StatelessWidget {
  const _HostRemotePanel({required this.room, required this.onAction});

  final RoomStore room;
  final SduiAction onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = room.view;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (room.roundModule != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'Раунд ${room.roundIndex ?? '?'} из ${room.totalRounds ?? '?'}',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.festive.iceBlue,
              ),
            ),
          ),
        if (room.totalRounds != null && room.totalRounds! > 1) ...[
              DropdownButtonFormField<int>(
                initialValue: room.roundIndex,
                decoration: const InputDecoration(labelText: 'Перейти к раунду'),
                items: [
                  for (var index = 1; index <= room.totalRounds!; index++)
                    DropdownMenuItem(
                      value: index,
                      child: Text('Раунд $index'),
                    ),
                ],
                onChanged: room.connection == WsConnectionStatus.connected
                    ? (index) {
                        if (index != null) {
                          room.sendHostAction('jump_round', {'index': index - 1});
                        }
                      }
                    : null,
              ),
              const SizedBox(height: 8),
        ],
        if (view != null)
          SduiRegistry.build(
            view,
            key: ValueKey(room.viewSeq),
            onAction: room.connection == WsConnectionStatus.connected
                ? onAction
                : null,
            lockAfterChoice: false,
          )
        else
          Text(
            room.playlistDone
                ? 'Раунды закончились.'
                : 'Ждём экран раунда от сервера…',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.festive.snowMuted,
            ),
          ),
        if ((room.playlistDone && (room.totalRounds ?? 0) > 0) ||
            (!room.playlistDone && (room.roundIndex ?? 0) > 1))
          OutlinedButton.icon(
            onPressed: room.connection != WsConnectionStatus.connected
                ? null
                : () => room.sendHostAction('prev_round'),
            icon: const Icon(Icons.arrow_back),
            label: Text(
              room.playlistDone
                  ? 'Повторить последний раунд'
                  : 'Предыдущий раунд',
            ),
          ),
      ],
    );
  }
}

class _RoomCodeCard extends StatelessWidget {
  const _RoomCodeCard({
    required this.code,
    required this.joinUrl,
    required this.onCopy,
  });

  final String code;
  final String joinUrl;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Text(
              'Код комнаты',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.festive.snowMuted,
              ),
            ),
            const SizedBox(height: 8),
            SelectableText(
              code,
              style: theme.textTheme.displayMedium?.copyWith(
                color: theme.festive.gold,
                letterSpacing: 12,
              ),
            ),
            const SizedBox(height: 12),
            JoinQrCode(url: joinUrl, size: 140),
            const SizedBox(height: 8),
            Text(
              'Наведите камеру телефона — откроется вход в комнату',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.festive.snowMuted,
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Скопировать'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.status});

  final SessionStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      SessionStatus.lobby => ('Лобби — ждём игроков', theme.festive.iceBlue),
      SessionStatus.running => ('Игра идёт', theme.festive.firGreenBright),
      SessionStatus.finished => ('Игра завершена', theme.festive.gold),
      SessionStatus.aborted => ('Комната закрыта', theme.colorScheme.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium?.copyWith(color: color),
      ),
    );
  }
}

class _PlayerTile extends StatelessWidget {
  const _PlayerTile({
    required this.player,
    required this.busy,
    required this.onPlus,
    required this.onMinus,
    required this.onCustomScore,
    required this.onKick,
  });

  final ScoreEntry player;
  final bool busy;
  final VoidCallback onPlus;
  final VoidCallback onMinus;
  final VoidCallback onCustomScore;
  final VoidCallback onKick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Text(player.emoji, style: const TextStyle(fontSize: 24)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(player.name, style: theme.textTheme.titleMedium),
            ),
            Text(
              '${player.score}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.festive.gold,
              ),
            ),
            IconButton(
              tooltip: 'Изменить счёт',
              onPressed: busy ? null : onCustomScore,
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            IconButton(
              tooltip: '−100',
              onPressed: busy ? null : onMinus,
              icon: const Icon(Icons.remove_circle_outline, size: 20),
            ),
            IconButton(
              tooltip: '+100',
              onPressed: busy ? null : onPlus,
              icon: const Icon(Icons.add_circle_outline, size: 20),
            ),
            IconButton(
              tooltip: 'Выгнать',
              onPressed: busy ? null : onKick,
              icon: Icon(
                Icons.person_remove_outlined,
                size: 20,
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
