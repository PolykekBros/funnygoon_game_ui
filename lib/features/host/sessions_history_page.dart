import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/models.dart';
import '../../api/sessions_api.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';

/// Host's session history with final scores for finished games.
class SessionsHistoryPage extends StatefulWidget {
  const SessionsHistoryPage({
    super.key,
    required this.apiClient,
    required this.store,
  });

  final ApiClient apiClient;
  final SessionStore store;

  @override
  State<SessionsHistoryPage> createState() => _SessionsHistoryPageState();
}

class _SessionsHistoryPageState extends State<SessionsHistoryPage> {
  late final SessionsApi _api = SessionsApi(widget.apiClient);
  late Future<List<Session>> _future = _load();

  Future<List<Session>> _load() async {
    final token = widget.store.hostToken;
    if (token == null) return const [];
    return _api.history(token: token);
  }

  void _refresh() {
    final future = _load();
    setState(() {
      _future = future;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('📜 История игр'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Session>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            final e = snapshot.error;
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    e is ApiException ? e.userMessage : '$e',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _refresh,
                    child: const Text('Повторить'),
                  ),
                ],
              ),
            );
          }
          final sessions = snapshot.data!;
          if (sessions.isEmpty) {
            return Center(
              child: Text(
                'Пока нет сыгранных комнат 🎄',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.festive.snowMuted,
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sessions.length,
            itemBuilder: (context, i) => _SessionCard(session: sessions[i]),
          );
        },
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final Session session;

  List<ScoreEntry> get _finalScores {
    final raw = session.state['final_scores'];
    if (raw is! List) return const [];
    final scores = raw
        .whereType<Map<String, dynamic>>()
        .map(ScoreEntry.fromJson)
        .toList();
    scores.sort((a, b) => b.score.compareTo(a.score));
    return scores;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (label, color) = switch (session.status) {
      SessionStatus.lobby => ('лобби', theme.festive.iceBlue),
      SessionStatus.running => ('идёт', theme.festive.firGreenBright),
      SessionStatus.finished => ('завершена', theme.festive.gold),
      SessionStatus.aborted => ('прервана', theme.colorScheme.error),
    };
    final scores = _finalScores;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  session.roomCode,
                  style: theme.textTheme.titleLarge?.copyWith(
                    letterSpacing: 4,
                    color: theme.festive.gold,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: color.withValues(alpha: 0.7)),
                  ),
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(color: color),
                  ),
                ),
                const Spacer(),
                Text(
                  _formatDate(session.createdAt),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.festive.snowMuted,
                  ),
                ),
              ],
            ),
            if (scores.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (var i = 0; i < scores.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          switch (i) {
                            0 => '🥇',
                            1 => '🥈',
                            2 => '🥉',
                            _ => '${i + 1}.',
                          },
                        ),
                      ),
                      Text(scores[i].emoji),
                      const SizedBox(width: 8),
                      Expanded(child: Text(scores[i].name)),
                      Text(
                        '${scores[i].score}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.festive.gold,
                        ),
                      ),
                    ],
                  ),
                ),
            ] else if (session.status == SessionStatus.finished) ...[
              const SizedBox(height: 8),
              Text(
                'Итоговый счёт не сохранён',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.festive.snowMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}