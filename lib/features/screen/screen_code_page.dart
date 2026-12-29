import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/sessions_api.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import '../../ws/ws_client.dart';
import 'screen_page.dart';

/// Asks for the room code, verifies it exists, then opens the TV shell.
class ScreenCodePage extends StatefulWidget {
  const ScreenCodePage({
    super.key,
    required this.apiClient,
    required this.store,
    this.clientFactory,
  });

  final ApiClient apiClient;
  final SessionStore store;

  /// Test seam forwarded to [ScreenPage] (fake WS server in tests).
  final WsClient Function()? clientFactory;

  @override
  State<ScreenCodePage> createState() => _ScreenCodePageState();
}

class _ScreenCodePageState extends State<ScreenCodePage> {
  late final SessionsApi _api = SessionsApi(widget.apiClient);
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final code = _code.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'Введите код комнаты.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.info(code);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => ScreenPage(
            apiClient: widget.apiClient,
            store: widget.store,
            roomCode: code,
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
    return Scaffold(
      appBar: AppBar(title: const Text('Экран для телевизора')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '📺',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.displayMedium,
                ),
                const SizedBox(height: 16),
                Text(
                  'Введите код комнаты, который открыл ведущий.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: theme.festive.snowMuted),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Код комнаты',
                    hintText: 'ABCD',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                  ),
                  onSubmitted: (_) => _open(),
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
                  onPressed: _busy ? null : _open,
                  icon: const Icon(Icons.tv),
                  label: const Text('Открыть экран'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
