import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/models.dart';
import '../../api/sessions_api.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import '../../ws/ws_client.dart';
import 'player_room_page.dart';

/// Join a room by code: preflight GET shows the room state before joining,
/// then POST join persists the reconnect identity and opens the controller.
class PlayerJoinPage extends StatefulWidget {
  const PlayerJoinPage({
    super.key,
    required this.apiClient,
    required this.store,
    this.initialCode = '',
    this.clientFactory,
  });

  final ApiClient apiClient;
  final SessionStore store;
  final String initialCode;

  /// Test seam forwarded to [PlayerRoomPage] (fake WS server in tests).
  final WsClient Function()? clientFactory;

  @override
  State<PlayerJoinPage> createState() => _PlayerJoinPageState();
}

class _PlayerJoinPageState extends State<PlayerJoinPage> {
  late final SessionsApi _api = SessionsApi(widget.apiClient);
  late final TextEditingController _code = TextEditingController(
    text: widget.initialCode,
  );
  final _name = TextEditingController();
  String _emoji = '🦊';
  bool _busy = false;
  String? _error;
  Session? _preflight;

  static const _emojis = ['🦊', '🎄', '⛄', '🦌', '🐧', '🎅', '🐻', '🍊', '❄️', '🔔'];

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  String get _normalizedCode => _code.text.trim().toUpperCase();

  Future<void> _preflightRoom() async {
    final code = _normalizedCode;
    if (code.isEmpty) {
      setState(() => _error = 'Введите код комнаты.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _preflight = null;
    });
    try {
      final info = await _api.info(code);
      if (!mounted) return;
      setState(() => _preflight = info.session);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final code = _normalizedCode;
    final name = _name.text.trim();
    if (code.isEmpty || name.isEmpty) {
      setState(() => _error = 'Нужны код комнаты и имя.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _api.join(code, name: name, emoji: _emoji);
      final identity = PlayerIdentity(
        roomCode: code,
        playerId: result.player.id,
        reconnectToken: result.reconnectToken,
        name: result.player.name,
        emoji: result.player.emoji,
      );
      await widget.store.savePlayerIdentity(identity);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PlayerRoomPage(
            apiClient: widget.apiClient,
            store: widget.store,
            identity: identity,
            clientFactory: widget.clientFactory,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.userMessage;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preflight = _preflight;
    return Scaffold(
      appBar: AppBar(title: const Text('Войти в комнату')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Код комнаты',
                    hintText: 'ABCD',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                  onChanged: (_) {
                    if (_preflight != null) setState(() => _preflight = null);
                  },
                  onSubmitted: (_) => _preflightRoom(),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _preflightRoom,
                  icon: const Icon(Icons.search),
                  label: const Text('Проверить комнату'),
                ),
                if (preflight != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    switch (preflight.status) {
                      SessionStatus.lobby =>
                        'Комната найдена — лобби, можно входить 🎄',
                      SessionStatus.running =>
                        'Комната найдена — игра уже идёт, вас добавят в следующий раунд',
                      _ => 'Комната уже закрыта для входа',
                    },
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color:
                          preflight.status == SessionStatus.lobby ||
                              preflight.status == SessionStatus.running
                          ? theme.festive.firGreenBright
                          : theme.colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _name,
                  maxLength: 24,
                  decoration: const InputDecoration(
                    labelText: 'Ваше имя',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Аватар', style: theme.textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final emoji in _emojis)
                      ChoiceChip(
                        label: Text(emoji, style: const TextStyle(fontSize: 20)),
                        selected: _emoji == emoji,
                        onSelected: (_) => setState(() => _emoji = emoji),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _busy ? null : _join,
                  icon: const Icon(Icons.login),
                  label: const Text('Войти'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
