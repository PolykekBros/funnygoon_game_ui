import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';

/// `player_list` — {players: [{id, name, emoji, is_active}]}: roster chips.
class PlayerListView extends StatelessWidget {
  const PlayerListView({super.key, required this.view});

  final Map<String, dynamic> view;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final players = ((view['players'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Игроки (${players.length})',
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final player in players)
                  Chip(
                    avatar: Text(player['emoji'] as String? ?? '🙂'),
                    label: Text(
                      player['name'] as String? ?? '',
                      style: TextStyle(
                        color: (player['is_active'] as bool? ?? true)
                            ? null
                            : theme.festive.snowMuted,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
