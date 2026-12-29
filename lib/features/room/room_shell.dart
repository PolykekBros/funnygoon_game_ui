import 'package:material_ui/material_ui.dart';

import '../../state/room_store.dart';
import '../../theme/palette.dart';
import '../../ws/ws_client.dart';

/// Compact connection status strip shown while (re)connecting.
/// Hidden when connected — the game UI speaks for itself then.
class ConnectionBanner extends StatelessWidget {
  const ConnectionBanner({super.key, required this.status});

  final WsConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == WsConnectionStatus.connected) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final (label, color) = switch (status) {
      WsConnectionStatus.connecting => ('Подключаемся…', theme.festive.iceBlue),
      WsConnectionStatus.reconnecting => (
        'Связь потеряна, переподключаемся…',
        theme.festive.gold,
      ),
      WsConnectionStatus.closed => ('Соединение закрыто', theme.colorScheme.error),
      WsConnectionStatus.connected => ('', theme.festive.iceBlue),
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: color.withValues(alpha: 0.15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (status != WsConnectionStatus.closed)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(strokeWidth: 2, color: color),
              ),
            ),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(color: color),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Terminal overlay for kick / room-closed: explains what happened and
/// offers the only sensible action — back to the landing.
class RoomExitOverlay extends StatelessWidget {
  const RoomExitOverlay({
    super.key,
    required this.message,
    required this.onExit,
  });

  final String message;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: AppPalette.night.withValues(alpha: 0.92),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('🎄', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: onExit,
                icon: const Icon(Icons.home_outlined),
                label: const Text('На главную'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Watches a [RoomStore] for transient errors and shows them as snackbars.
/// Attach once per shell; terminal states (kick/closed) are handled by the
/// shell itself via [RoomExitOverlay].
class RoomErrorListener {
  RoomErrorListener(this._store, this._messenger) {
    _store.addListener(_onChanged);
  }

  final RoomStore _store;
  final ScaffoldMessengerState _messenger;
  String? _shown;

  void _onChanged() {
    final error = _store.lastError;
    if (error == null || error == _shown) return;
    if (_store.kicked || _store.roomClosed) return;
    _shown = error;
    _messenger.showSnackBar(SnackBar(content: Text(error)));
  }

  void dispose() {
    _store.removeListener(_onChanged);
  }
}
