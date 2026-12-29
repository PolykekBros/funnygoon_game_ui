import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/models.dart';
import '../../api/sessions_api.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';

/// Opens a room on entry, then shows the shareable code + lobby roster.
/// REST polling keeps the roster fresh until the WS stage lands; once the
/// game starts, live control moves to the host remote (Stage 4).
class RoomPage extends StatefulWidget {
  const RoomPage({
    super.key,
    required this.apiClient,
    required this.store,
    this.gameId,
    this.gameTitle,
    this.pollInterval = const Duration(seconds: 3),
  });

  final ApiClient apiClient;
  final SessionStore store;
  final String? gameId;
  final String? gameTitle;
  final Duration pollInterval;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late final SessionsApi _api = SessionsApi(widget.apiClient);

  Session? _session;
  List<Player> _players = const [];
  String? _fatalError;
  String? _actionError;
  bool _busy = false;
  Timer? _pollTimer;

  String? get _token => widget.store.hostToken;

  @override
  void initState() {
    super.initState();
    _openRoom();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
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
      await _refreshRoster();
      _pollTimer = Timer.periodic(widget.pollInterval, (_) => _refreshRoster());
    } on ApiException catch (e) {
      if (mounted) setState(() => _fatalError = e.userMessage);
    }
  }

  Future<void> _refreshRoster() async {
    final session = _session;
    if (session == null || _busy) return;
    try {
      final info = await _api.info(session.roomCode);
      if (!mounted) return;
      setState(() {
        _session = info.session;
        _players = info.players.where((p) => p.isActive).toList();
      });
      if (info.session.status != SessionStatus.lobby) {
        _pollTimer?.cancel();
      }
    } on ApiException catch (e) {
      // Transient poll failures are non-fatal; keep the last roster.
      if (e.isNotFound && mounted) {
        _pollTimer?.cancel();
        setState(() => _fatalError = e.userMessage);
      }
    }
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
    // Refresh after _busy clears, otherwise _refreshRoster would bail out.
    await _refreshRoster();
  }

  Future<void> _start() async {
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(() async {
      final updated = await _api.start(session.roomCode, token: token);
      if (mounted) setState(() => _session = updated);
    });
    _pollTimer?.cancel();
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
    _pollTimer?.cancel();
    try {
      await _api.abort(session.roomCode, token: token);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) setState(() => _actionError = e.userMessage);
    }
  }

  Future<void> _kick(Player player) async {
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
      () => _api.kick(session.roomCode, player.id, token: token),
    );
  }

  Future<void> _adjustScore(Player player, int delta) async {
    final token = _token;
    final session = _session;
    if (token == null || session == null) return;
    await _runAction(
      () => _api.adjustScore(
        session.roomCode,
        player.id,
        token: token,
        delta: delta,
      ),
    );
  }

  void _copyCode() {
    final code = _session?.roomCode;
    if (code == null) return;
    Clipboard.setData(ClipboardData(text: code));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Код комнаты скопирован')));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = _session;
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
          : Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RoomCodeCard(code: session.roomCode, onCopy: _copyCode),
                      const SizedBox(height: 16),
                      _StatusBanner(status: session.status),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Text(
                            'Игроки (${_players.length}/12)',
                            style: theme.textTheme.titleLarge,
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Обновить',
                            onPressed: _refreshRoster,
                            icon: const Icon(Icons.refresh),
                          ),
                        ],
                      ),
                      if (_players.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text(
                            'Пока никто не зашёл.\nПродиктуйте гостям код комнаты 🎄',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyLarge?.copyWith(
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
                            onKick: () => _kick(player),
                          ),
                      if (_actionError != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _actionError!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (session.status == SessionStatus.lobby)
                        FilledButton.icon(
                          onPressed: _busy ? null : _start,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Начать игру'),
                        )
                      else if (session.status == SessionStatus.running)
                        FilledButton.icon(
                          onPressed: _busy ? null : _finish,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppPalette.firGreen,
                          ),
                          icon: const Icon(Icons.flag),
                          label: const Text('Завершить игру'),
                        ),
                      if (session.status == SessionStatus.running) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Игра идёт. Полноценный пульт раундов появится '
                          'в следующем этапе — пока доступны счёт и завершение.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.festive.snowMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _RoomCodeCard extends StatelessWidget {
  const _RoomCodeCard({required this.code, required this.onCopy});

  final String code;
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
    required this.onKick,
  });

  final Player player;
  final bool busy;
  final VoidCallback onPlus;
  final VoidCallback onMinus;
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