import 'package:material_ui/material_ui.dart';

import '../../state/session_store.dart';
import '../../theme/palette.dart';

/// Bottom sheet with persisted client settings (sound, reduced motion).
/// Shared by the landing page and the host dashboard.
Future<void> showSettingsSheet(BuildContext context, SessionStore store) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppPalette.nightSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => SettingsSheet(store: store),
  );
}

class SettingsSheet extends StatelessWidget {
  const SettingsSheet({super.key, required this.store});

  final SessionStore store;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '⚙️ Настройки',
                style: theme.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                secondary: const Text('🔔', style: TextStyle(fontSize: 24)),
                title: const Text('Звуки'),
                subtitle: const Text('Эффекты раундов и таймера'),
                value: store.soundEnabled,
                onChanged: store.setSoundEnabled,
              ),
              SwitchListTile(
                secondary: const Text('❄️', style: TextStyle(fontSize: 24)),
                title: const Text('Меньше анимаций'),
                subtitle: const Text('Снег и гирлянды без движения — для слабых устройств'),
                value: store.reduceMotion,
                onChanged: store.setReduceMotion,
              ),
            ],
          ),
        ),
      ),
    );
  }
}