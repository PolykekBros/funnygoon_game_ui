import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';

/// `leaderboard` — {scores: [{player_id, name, emoji?, score}]}: sorted
/// standings with medals for the podium.
class LeaderboardView extends StatelessWidget {
  const LeaderboardView({super.key, required this.view});

  final Map<String, dynamic> view;

  static const _medals = ['🥇', '🥈', '🥉'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scores = ((view['scores'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList()
      ..sort((a, b) =>
          ((b['score'] as num?) ?? 0).compareTo((a['score'] as num?) ?? 0));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Таблица лидеров',
                style: theme.textTheme.titleLarge
                    ?.copyWith(color: theme.festive.gold),
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            for (var i = 0; i < scores.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        i < _medals.length ? _medals[i] : '${i + 1}',
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    Text(scores[i]['emoji'] as String? ?? '🙂'),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        scores[i]['name'] as String? ?? '',
                        style: theme.textTheme.bodyLarge,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      '${(scores[i]['score'] as num?)?.toInt() ?? 0}',
                      style: theme.textTheme.titleMedium
                          ?.copyWith(color: theme.festive.firGreenBright),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
