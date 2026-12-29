import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/hosts_api.dart';
import '../../state/session_store.dart';
import '../../theme/decorations.dart';
import '../../theme/palette.dart';
import '../host/host_auth_page.dart';
import '../host/host_dashboard_page.dart';
import '../player/player_join_page.dart';
import '../player/player_room_page.dart';
import '../screen/screen_code_page.dart';
import '../settings/settings_sheet.dart';

/// Entry screen: pick a role (Screen / Host / Player) under the snowfall.
/// Also shows server health and the stored host profile.
class LandingPage extends StatefulWidget {
  const LandingPage({
    super.key,
    required this.apiClient,
    required this.store,
    this.healthPollInterval = const Duration(seconds: 30),
    this.initialJoinCode = '',
  });

  final ApiClient apiClient;
  final SessionStore store;
  final Duration healthPollInterval;

  /// From a QR join link (`/?join=CODE`): open the join form on startup.
  final String initialJoinCode;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

enum _Health { checking, online, offline }

class _LandingPageState extends State<LandingPage> {
  _Health _health = _Health.checking;
  Timer? _healthTimer;
  bool _validatingToken = false;

  HostsApi get _hostsApi => HostsApi(widget.apiClient);

  @override
  void initState() {
    super.initState();
    _checkHealth();
    _healthTimer = Timer.periodic(
      widget.healthPollInterval,
      (_) => _checkHealth(),
    );
    _validateStoredToken();
    if (widget.initialJoinCode.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PlayerJoinPage(
              apiClient: widget.apiClient,
              store: widget.store,
              initialCode: widget.initialJoinCode,
            ),
          ),
        );
      });
    }
  }

  @override
  void dispose() {
    _healthTimer?.cancel();
    super.dispose();
  }

  Future<void> _checkHealth() async {
    final ok = await widget.apiClient.health();
    if (!mounted) return;
    setState(() => _health = ok ? _Health.online : _Health.offline);
  }

  /// A stored token may be revoked/expired server-side; drop it if so.
  Future<void> _validateStoredToken() async {
    final token = widget.store.hostToken;
    if (token == null) return;
    setState(() => _validatingToken = true);
    try {
      final profile = await _hostsApi.me(token);
      await widget.store.saveHost(token: token, profile: profile);
    } on ApiException catch (e) {
      if (e.isUnauthorized) await widget.store.clearHost();
    } finally {
      if (mounted) setState(() => _validatingToken = false);
    }
  }

  void _openHost() {
    if (widget.store.isHostLoggedIn) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HostDashboardPage(
            apiClient: widget.apiClient,
            store: widget.store,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HostAuthPage(
          hostsApi: _hostsApi,
          store: widget.store,
          onAuthenticated: () {
            Navigator.of(context).pop();
            _openHost();
          },
        ),
      ),
    );
  }

  void _openScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ScreenCodePage(apiClient: widget.apiClient, store: widget.store),
      ),
    );
  }

  void _openPlayer() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PlayerJoinPage(apiClient: widget.apiClient, store: widget.store),
      ),
    );
  }

  void _rejoinPlayer() {
    final identity = widget.store.playerIdentity;
    if (identity == null) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PlayerRoomPage(
          apiClient: widget.apiClient,
          store: widget.store,
          identity: identity,
        ),
      ),
    );
  }

  Future<void> _logoutHost() async {
    await widget.store.clearHost();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Вы вышли из профиля ведущего')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = widget.store.reduceMotion;
    return Scaffold(
      floatingActionButton: FloatingActionButton.small(
        tooltip: 'Настройки',
        onPressed: () => showSettingsSheet(context, widget.store),
        child: const Icon(Icons.settings),
      ),
      body: Stack(
        children: [
          Snowfall(enabled: !reduceMotion),
          SafeArea(
            child: Column(
              children: [
                Garland(animated: !reduceMotion),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '🎄 FunnyGoon',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.displaySmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Новогодняя вечеринка с играми: экран на телевизоре, '
                              'телефоны — в руках гостей.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: theme.festive.snowMuted,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Center(child: _HealthChip(health: _health)),
                            const SizedBox(height: 24),
                            _RoleCard(
                              icon: '📺',
                              title: 'Экран',
                              subtitle:
                                  'Большой экран для всех: лобби, раунды и счёт',
                              accent: theme.festive.iceBlue,
                              onTap: _openScreen,
                            ),
                            _RoleCard(
                              icon: '🎅',
                              title: 'Ведущий',
                              subtitle: widget.store.isHostLoggedIn
                                  ? 'Вы вошли как ${widget.store.hostProfile?.displayName ?? 'ведущий'}'
                                  : 'Создавайте игры и управляйте комнатой',
                              accent: AppPalette.santaRed,
                              onTap: _openHost,
                              trailing: _validatingToken
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : widget.store.isHostLoggedIn
                                  ? IconButton(
                                      tooltip: 'Выйти',
                                      onPressed: _logoutHost,
                                      icon: const Icon(Icons.logout, size: 20),
                                    )
                                  : null,
                            ),
                            _RoleCard(
                              icon: '📱',
                              title: 'Игрок',
                              subtitle: 'Войти в комнату по коду с телефона',
                              accent: theme.festive.firGreenBright,
                              onTap: _openPlayer,
                            ),
                            if (widget.store.playerIdentity != null)
                              _RoleCard(
                                icon: widget.store.playerIdentity!.emoji,
                                title:
                                    'Вернуться как ${widget.store.playerIdentity!.name}',
                                subtitle:
                                    'Комната ${widget.store.playerIdentity!.roomCode}',
                                accent: theme.festive.gold,
                                onTap: _rejoinPlayer,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthChip extends StatelessWidget {
  const _HealthChip({required this.health});

  final _Health health;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, label) = switch (health) {
      _Health.checking => (theme.festive.snowMuted, 'Проверяем сервер…'),
      _Health.online => (theme.festive.firGreenBright, 'Сервер доступен'),
      _Health.offline => (theme.colorScheme.error, 'Сервер недоступен'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppPalette.nightSurface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(label, style: theme.textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    this.trailing,
  });

  final String icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;
  final Widget? trailing;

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
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withValues(alpha: 0.5)),
                ),
                child: Text(icon, style: const TextStyle(fontSize: 28)),
              ),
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
              trailing ??
                  Icon(Icons.chevron_right, color: theme.festive.snowMuted),
            ],
          ),
        ),
      ),
    );
  }
}