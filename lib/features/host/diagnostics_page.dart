import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';

/// Host «Диагностика»: parses the Prometheus text from GET /metrics into
/// human-readable counters and live-room gauges.
class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({
    super.key,
    required this.apiClient,
    required this.store,
  });

  final ApiClient apiClient;
  final SessionStore store;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

/// One parsed `name value` sample line.
class MetricSample {
  const MetricSample(this.name, this.value);

  final String name;
  final num value;
}

/// Parses Prometheus exposition text: skips `#` comments, keeps numeric
/// samples. Labels (not emitted by this backend) would be stripped.
List<MetricSample> parseMetrics(String text) {
  final samples = <MetricSample>[];
  for (final line in text.split('\n')) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length < 2) continue;
    final value = num.tryParse(parts.last);
    if (value == null) continue;
    final name = parts.first.split('{').first;
    samples.add(MetricSample(name, value));
  }
  return samples;
}

const _labels = <String, (String, String)>{
  'funnygoon_rooms': ('🚪', 'Открытых комнат'),
  'funnygoon_players': ('📱', 'Игроков в комнатах'),
  'funnygoon_ws_connections': ('🔌', 'WS-подключений'),
  'funnygoon_sessions_created_total': ('🎬', 'Комнат создано'),
  'funnygoon_players_joined_total': ('🎉', 'Входов игроков'),
  'funnygoon_rounds_started_total': ('▶️', 'Раундов начато'),
  'funnygoon_rounds_completed_total': ('🏁', 'Раундов завершено'),
  'funnygoon_ws_messages_in_total': ('✉️', 'WS-сообщений получено'),
  'funnygoon_rate_limited_total': ('⛔', 'Отклонено по лимиту'),
};

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  List<MetricSample>? _samples;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final text = await widget.apiClient.getText(
        '/metrics',
        token: widget.store.hostToken,
      );
      if (!mounted) return;
      setState(() {
        _samples = parseMetrics(text);
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.userMessage;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('🩺 Диагностика'),
        actions: [
          IconButton(
            tooltip: 'Обновить',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: _body(theme),
        ),
      ),
    );
  }

  Widget _body(ThemeData theme) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.error),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _load,
              child: const Text('Повторить'),
            ),
          ],
        ),
      );
    }
    final samples = _samples!;
    if (samples.isEmpty) {
      return Center(
        child: Text(
          'Сервер не отдал метрик.',
          style: theme.textTheme.bodyLarge
              ?.copyWith(color: theme.festive.snowMuted),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final sample in samples)
          _MetricTile(
            icon: _labels[sample.name]?.$1 ?? '📊',
            label: _labels[sample.name]?.$2 ?? sample.name,
            value: sample.value,
          ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final String icon;
  final String label;
  final num value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: ListTile(
        leading: Text(icon, style: const TextStyle(fontSize: 24)),
        title: Text(label, style: theme.textTheme.titleMedium),
        trailing: Text(
          '$value',
          style: theme.textTheme.headlineSmall
              ?.copyWith(color: theme.festive.gold),
        ),
      ),
    );
  }
}