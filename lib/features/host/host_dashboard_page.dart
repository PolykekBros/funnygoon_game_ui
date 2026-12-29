import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../api/models.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import '../settings/settings_sheet.dart';
import 'diagnostics_page.dart';
import 'game_editor_page.dart';
import 'games_page.dart';
import 'room_page.dart';
import 'sessions_history_page.dart';

/// Host home after auth: shortcuts to games, rooms and history.
class HostDashboardPage extends StatelessWidget {
  const HostDashboardPage({
    super.key,
    required this.apiClient,
    required this.store,
  });

  final ApiClient apiClient;
  final SessionStore store;

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _openRoomPicker(BuildContext context) async {
    final token = store.hostToken;
    if (token == null) return;
    final game = await showModalBottomSheet<_GameChoice>(
      context: context,
      backgroundColor: AppPalette.nightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) =>
          _RoomGamePicker(apiClient: apiClient, token: token),
    );
    if (game == null || !context.mounted) return;
    _push(
      context,
      RoomPage(
        apiClient: apiClient,
        store: store,
        gameId: game.gameId,
        gameTitle: game.title,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = store.hostProfile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('🎅 Пульт ведущего'),
        actions: [
          IconButton(
            tooltip: 'Настройки',
            icon: const Icon(Icons.settings),
            onPressed: () => showSettingsSheet(context, store),
          ),
          IconButton(
            tooltip: 'Выйти',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await store.clearHost();
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (profile != null)
                  Text(
                    'Привет, ${profile.displayName}!',
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                const SizedBox(height: 24),
                _DashboardCard(
                  icon: '🎮',
                  title: 'Мои игры',
                  subtitle: 'Библиотека игр и редактор раундов',
                  onTap: () => _push(
                    context,
                    GamesPage(apiClient: apiClient, store: store),
                  ),
                ),
                _DashboardCard(
                  icon: '🚪',
                  title: 'Открыть комнату',
                  subtitle: 'Новая комната: с игрой или свободное лобби',
                  onTap: () => _openRoomPicker(context),
                ),
                _DashboardCard(
                  icon: '📜',
                  title: 'История игр',
                  subtitle: 'Прошлые комнаты и итоговый счёт',
                  onTap: () => _push(
                    context,
                    SessionsHistoryPage(apiClient: apiClient, store: store),
                  ),
                ),
                _DashboardCard(
                  icon: '✏️',
                  title: 'Новая игра',
                  subtitle: 'Собрать плейлист раундов с нуля',
                  onTap: () => _push(
                    context,
                    GameEditorPage(apiClient: apiClient, store: store),
                  ),
                ),
                _DashboardCard(
                  icon: '🩺',
                  title: 'Диагностика',
                  subtitle: 'Метрики сервера: комнаты, игроки, раунды',
                  onTap: () => _push(
                    context,
                    DiagnosticsPage(apiClient: apiClient, store: store),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  const _DashboardCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Text(icon, style: const TextStyle(fontSize: 32)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.festive.snowMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: theme.festive.snowMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom-sheet result: null gameId = free-play lobby.
class _GameChoice {
  const _GameChoice({this.gameId, this.title});

  final String? gameId;
  final String? title;
}

class _RoomGamePicker extends StatefulWidget {
  const _RoomGamePicker({required this.apiClient, required this.token});

  final ApiClient apiClient;
  final String token;

  @override
  State<_RoomGamePicker> createState() => _RoomGamePickerState();
}

class _RoomGamePickerState extends State<_RoomGamePicker> {
  late final Future<List<Game>> _games = GamesApi(
    widget.apiClient,
  ).list(token: widget.token);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'С чем открыть комнату?',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const Text('🎲', style: TextStyle(fontSize: 24)),
              title: const Text('Свободное лобби'),
              subtitle: const Text('Без плейлиста — ручное управление счётом'),
              onTap: () => Navigator.of(context).pop(const _GameChoice()),
            ),
            const Divider(),
            Flexible(
              child: FutureBuilder<List<Game>>(
                future: _games,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (snapshot.hasError) {
                    final e = snapshot.error;
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        e is ApiException
                            ? e.userMessage
                            : 'Не удалось загрузить игры',
                        style: TextStyle(color: theme.colorScheme.error),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  final games = snapshot.data!;
                  if (games.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Игр пока нет — создайте игру или откройте свободное лобби.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.festive.snowMuted,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: games.length,
                    itemBuilder: (context, i) {
                      final game = games[i];
                      return ListTile(
                        leading: const Text(
                          '🎮',
                          style: TextStyle(fontSize: 24),
                        ),
                        title: Text(game.title),
                        subtitle: Text('${game.rounds.length} раунд(ов)'),
                        onTap: () => Navigator.of(context).pop(
                          _GameChoice(gameId: game.id, title: game.title),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}