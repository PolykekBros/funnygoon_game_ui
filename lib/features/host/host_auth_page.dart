import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/api_exception.dart';
import '../../api/hosts_api.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';

/// Host entry: register a new host or paste an existing token.
/// On success the token is persisted and the profile validated via /me.
class HostAuthPage extends StatefulWidget {
  const HostAuthPage({
    super.key,
    required this.hostsApi,
    required this.store,
    this.onAuthenticated,
  });

  final HostsApi hostsApi;
  final SessionStore store;
  final VoidCallback? onAuthenticated;

  @override
  State<HostAuthPage> createState() => _HostAuthPageState();
}

class _HostAuthPageState extends State<HostAuthPage> {
  final _nameController = TextEditingController();
  final _tokenController = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _issuedToken;

  @override
  void dispose() {
    _nameController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Введите имя ведущего.');
      return Future.value();
    }
    return _run(() async {
      final result = await widget.hostsApi.register(name);
      await widget.store.saveHost(token: result.token, profile: result.host);
      if (!mounted) return;
      // The token is shown once by the server; keep a copy visible until
      // the user confirms they saved it.
      setState(() => _issuedToken = result.token);
    });
  }

  Future<void> _loginWithToken() {
    final token = _tokenController.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Вставьте токен ведущего.');
      return Future.value();
    }
    return _run(() async {
      final profile = await widget.hostsApi.me(token);
      await widget.store.saveHost(token: token, profile: profile);
      if (!mounted) return;
      widget.onAuthenticated?.call();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ведущий')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: _issuedToken != null
                ? _TokenIssuedCard(
                    token: _issuedToken!,
                    onDone: () => widget.onAuthenticated?.call(),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('🎅 Вход ведущего', style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(
                        'Ведущий управляет игрой: открывает комнаты, запускает раунды и следит за счётом.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.festive.snowMuted,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Новый ведущий', style: theme.textTheme.titleMedium),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Имя ведущего',
                                  hintText: 'Например, Дед Мороз',
                                ),
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _busy ? null : _register(),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _busy ? null : _register,
                                child: const Text('Создать ведущего'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('У меня уже есть токен', style: theme.textTheme.titleMedium),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _tokenController,
                                decoration: const InputDecoration(
                                  labelText: 'Токен ведущего',
                                ),
                                obscureText: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _busy ? null : _loginWithToken(),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton(
                                onPressed: _busy ? null : _loginWithToken,
                                child: const Text('Войти по токену'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_busy) ...[
                        const SizedBox(height: 16),
                        const Center(child: CircularProgressIndicator()),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: TextStyle(color: theme.colorScheme.error),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _TokenIssuedCard extends StatelessWidget {
  const _TokenIssuedCard({required this.token, required this.onDone});

  final String token;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('🎁 Ведущий создан!', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text(
              'Токен показывается только один раз. Он сохранён на этом устройстве, '
              'но запишите его, чтобы входить с других устройств.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.festive.snowMuted,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppPalette.night,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.festive.gold.withValues(alpha: 0.5)),
              ),
              child: SelectableText(
                token,
                style: theme.textTheme.bodyLarge?.copyWith(
                  fontFamily: 'monospace',
                  color: theme.festive.gold,
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: token));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Токен скопирован')),
                );
              },
              icon: const Icon(Icons.copy),
              label: const Text('Скопировать'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onDone,
              child: const Text('Я сохранил(а) токен — продолжить'),
            ),
          ],
        ),
      ),
    );
  }
}