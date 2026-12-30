import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'widgets/betting_control_view.dart';
import 'widgets/button_grid_view.dart';
import 'widgets/leaderboard_view.dart';
import 'widgets/player_list_view.dart';
import 'widgets/text_display_view.dart';
import 'widgets/text_input_view.dart';

/// Called when a player interacts with an input primitive.
typedef SduiAction = void Function(Map<String, dynamic> payload);

/// Registry mapping SDUI `type` → widget. Unknown types render a fallback
/// card instead of crashing, so a newer backend never breaks this client.
abstract final class SduiRegistry {
  static const knownTypes = {
    'text_display',
    'text_input',
    'button_grid',
    'betting_control',
    'player_list',
    'leaderboard',
    'stack',
  };

  static Widget build(
    Map<String, dynamic> view, {
    Key? key,
    SduiAction? onAction,
    bool lockAfterChoice = true,
  }) {
    return KeyedSubtree(
      key: key,
      child: _build(view, onAction, lockAfterChoice),
    );
  }

  static Widget _build(
    Map<String, dynamic> view,
    SduiAction? onAction,
    bool lockAfterChoice,
  ) {
    final type = view['type'] as String? ?? '';
    switch (type) {
      case 'text_display':
        return TextDisplayView(view: view);
      case 'text_input':
        return TextInputView(view: view, onAction: onAction);
      case 'button_grid':
        return ButtonGridView(
          view: view,
          onAction: onAction,
          lockAfterChoice: lockAfterChoice,
        );
      case 'betting_control':
        return BettingControlView(view: view, onAction: onAction);
      case 'timer':
        return const SizedBox.shrink(); // Ignore legacy timer views.
      case 'player_list':
        return PlayerListView(view: view);
      case 'leaderboard':
        return LeaderboardView(view: view);
      case 'stack':
        final children = (view['children'] as List?)
                ?.whereType<Map>()
                .map((child) => _build(
                      Map<String, dynamic>.from(child),
                      onAction,
                      lockAfterChoice,
                    ))
                .toList() ??
            const <Widget>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              children[i],
            ],
          ],
        );
      default:
        return UnknownView(type: type);
    }
  }
}

/// Fallback for views this client version does not know yet.
class UnknownView extends StatelessWidget {
  const UnknownView({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.extension_off_outlined,
              size: 40,
              color: theme.festive.snowMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'Неизвестный экран',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              type.isEmpty
                  ? 'Обновите приложение'
                  : 'Тип: $type — обновите приложение',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.festive.snowMuted,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
