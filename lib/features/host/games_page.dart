import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../api/models.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import 'game_editor_page.dart';
import 'round_modules.dart';

/// Game library: public games + own (when logged in). Own games can be
/// edited or deleted; any game can be opened as a room.
class GamesPage extends StatefulWidget {
  const GamesPage({super.key, required this.apiClient, required this.store});

  final ApiClient apiClient;
  final SessionStore store;

  @override
  State<GamesPage> createState() => _GamesPageState();
}

class _GamesPageState extends State<GamesPage> {
  late final GamesApi _api = GamesApi(widget.apiClient);
  late Future<List<Game>> _future = _load();
  bool _busy = false;

  Future<List<Game>> _load() => _api.list(token: widget.store.hostToken);

  void _refresh() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  void _showError(Object error) {
    if (!mounted) return;
    final message = error is ApiException ? error.userMessage : '$error';
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(Game game) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => GameEditorPage(
          apiClient: widget.apiClient,
          store: widget.store,
          game: game,
        ),
      ),
    );
    if (saved == true) _refresh();
  }

  Future<void> _create() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => GameEditorPage(
          apiClient: widget.apiClient,
          store: widget.store,
        ),
      ),
    );
    if (saved == true) _refresh();
  }

  Future<void> _delete(Game game) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить игру?'),
        content: Text('«${game.title}» будет удалена безвозвратно.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final token = widget.store.hostToken;
    if (token == null) return;
    setState(() => _busy = true);
    try {
      await _api.delete(game.id, token: token);
      _refresh();
    } catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hostId = widget.store.hostProfile?.id;
    return Scaffold(
      appBar: AppBar(
        title: const Text('🎮 Мои игры'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: widget.store.isHostLoggedIn
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.add),
              label: const Text('Новая игра'),
            )
          : null,
      body: FutureBuilder<List<Game>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final e = snapshot.error;
            return _ErrorRetry(
              message: e is ApiException ? e.userMessage : '$e',
              onRetry: _refresh,
            );
          }
          final games = snapshot.data!;
          if (games.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Игр пока нет.\nСоздайте первую — соберите плейлист раундов 🎄',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.festive.snowMuted,
                  ),
                ),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemCount: games.length,
              itemBuilder: (context, i) {
                final game = games[i];
                final isOwn = hostId != null && game.ownerHostId == hostId;
                return _GameCard(
                  game: game,
                  isOwn: isOwn,
                  busy: _busy,
                  onEdit: isOwn ? () => _edit(game) : null,
                  onDelete: isOwn ? () => _delete(game) : null,
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.game,
    required this.isOwn,
    required this.busy,
    this.onEdit,
    this.onDelete,
  });

  final Game game;
  final bool isOwn;
  final bool busy;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(game.title, style: theme.textTheme.titleLarge),
                ),
                if (game.isPublic)
                  const _Badge(label: 'публичная', color: AppPalette.firGreen)
                else
                  const _Badge(label: 'приватная', color: AppPalette.nightOutline),
                if (isOwn) ...[
                  const SizedBox(width: 6),
                  _Badge(label: 'моя', color: AppPalette.santaRedDeep),
                ],
              ],
            ),
            if (game.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                game.description,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.festive.snowMuted,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < game.rounds.length; i++)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(
                      '${i + 1}. ${roundModuleTitle(game.rounds[i].module)}',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
                if (game.rounds.isEmpty)
                  Text(
                    'Плейлист пуст',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.festive.snowMuted,
                    ),
                  ),
              ],
            ),
            if (isOwn) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : onEdit,
                    icon: const Icon(Icons.edit, size: 18),
                    label: const Text('Изменить'),
                  ),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    onPressed: busy ? null : onDelete,
                    style: TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.error,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Удалить'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color),
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    );
  }
}

class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Повторить')),
        ],
      ),
    );
  }
}