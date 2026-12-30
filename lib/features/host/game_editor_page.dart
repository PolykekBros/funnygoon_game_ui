import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
import '../../api/api_exception.dart';
import '../../api/games_api.dart';
import '../../api/models.dart';
import '../../state/session_store.dart';
import '../../theme/palette.dart';
import 'round_config_form.dart';
import 'round_modules.dart';

/// Create or edit a game: metadata + rounds playlist.
/// Rounds are configured with form controls (questions and scoring) —
/// no JSON typing required for the shipped modules.
/// Pops `true` when saved so callers can refresh.
class GameEditorPage extends StatefulWidget {
  const GameEditorPage({
    super.key,
    required this.apiClient,
    required this.store,
    this.game,
  });

  final ApiClient apiClient;
  final SessionStore store;

  /// Null = create mode.
  final Game? game;

  @override
  State<GameEditorPage> createState() => _GameEditorPageState();
}

class _RoundDraft {
  _RoundDraft({required this.module, this.config = const {}})
    : customEntry = module.isNotEmpty && roundModuleById(module) == null;

  String module;
  Map<String, dynamic> config;

  /// Host chose "enter module id manually" in the picker.
  bool customEntry;

  /// Raw JSON fallback validity.
  bool configValid = true;
}

class _GameEditorPageState extends State<GameEditorPage> {
  late final GamesApi _api = GamesApi(widget.apiClient);
  late final TextEditingController _slug = TextEditingController(
    text: widget.game?.slug ?? '',
  );
  late final TextEditingController _title = TextEditingController(
    text: widget.game?.title ?? '',
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.game?.description ?? '',
  );
  late bool _isPublic = widget.game?.isPublic ?? false;
  late final List<_RoundDraft> _rounds = [
    for (final r in widget.game?.rounds ?? const <RoundSpec>[])
      _RoundDraft(module: r.module, config: r.config),
  ];

  bool _busy = false;
  String? _error;

  bool get _isEdit => widget.game != null;

  @override
  void dispose() {
    _slug.dispose();
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  /// Validates fields and builds the rounds payload; sets [_error] on fail.
  List<RoundSpec>? _buildRounds() {
    final rounds = <RoundSpec>[];
    for (var i = 0; i < _rounds.length; i++) {
      final draft = _rounds[i];
      if (draft.module.trim().isEmpty) {
        setState(() => _error = 'Раунд ${i + 1}: выберите модуль.');
        return null;
      }
      if (!draft.configValid) {
        setState(() => _error = 'Раунд ${i + 1}: некорректный JSON в config.');
        return null;
      }
      final config = Map<String, dynamic>.of(draft.config);
      if (roundModuleById(draft.module) != null) config.remove('timers');
      if (draft.module == 'guess_the_answer' && config['questions'] is List) {
        final questions = config['questions'] as List;
        for (var j = 0; j < questions.length; j++) {
          final question = questions[j];
          final text = question is Map ? question['text'] : null;
          final options = question is Map ? question['options'] : null;
          if (text is! String ||
              text.trim().isEmpty ||
              options is! List ||
              options.length != 3 ||
              !options.every((o) => o is String && o.trim().isNotEmpty)) {
            setState(
              () => _error =
                  'Раунд ${i + 1}, вопрос ${j + 1}: '
                  'заполните вопрос и три варианта ответа.',
            );
            return null;
          }
        }
      }
      rounds.add(RoundSpec(module: draft.module.trim(), config: config));
    }
    return rounds;
  }

  Future<void> _save() async {
    final token = widget.store.hostToken;
    if (token == null) {
      setState(() => _error = 'Нужен вход ведущего.');
      return;
    }
    final title = _title.text.trim();
    final slug = _slug.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Введите название игры.');
      return;
    }
    if (!_isEdit && !RegExp(r'^[a-z0-9][a-z0-9_-]*$').hasMatch(slug)) {
      setState(
        () => _error =
            'Slug: латиница в нижнем регистре, цифры, дефис и подчёркивание.',
      );
      return;
    }
    final rounds = _buildRounds();
    if (rounds == null) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isEdit) {
        await _api.update(
          widget.game!.id,
          token: token,
          title: title,
          description: _description.text.trim(),
          isPublic: _isPublic,
          rounds: rounds,
        );
      } else {
        await _api.create(
          token: token,
          slug: slug,
          title: title,
          description: _description.text.trim(),
          isPublic: _isPublic,
          rounds: rounds,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.userMessage);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _addRound() {
    setState(() => _rounds.add(_RoundDraft(module: '')));
  }

  void _removeRound(int index) {
    setState(() => _rounds.removeAt(index));
  }

  void _moveRound(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _rounds.length) return;
    setState(() {
      final draft = _rounds.removeAt(index);
      _rounds.insert(target, draft);
    });
  }

  Future<void> _pickModule(int index) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppPalette.nightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Модуль раунда',
              style: Theme.of(sheetContext).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            for (final m in knownRoundModules)
              ListTile(
                title: Text(m.title),
                subtitle: Text(m.description),
                onTap: () => Navigator.of(sheetContext).pop(m.id),
              ),
            ListTile(
              leading: const Icon(Icons.tune),
              title: const Text('Другой модуль…'),
              subtitle: const Text('Ввести id вручную'),
              onTap: () => Navigator.of(sheetContext).pop(''),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      final draft = _rounds[index];
      draft.module = picked;
      draft.customEntry = picked.isEmpty;
      // Config schema differs per module — start clean on switch.
      draft.config = const {};
      draft.configValid = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? '✏️ Изменить игру' : '✏️ Новая игра'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'Название',
                    hintText: 'Новогодняя вечеринка',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _slug,
                  enabled: !_isEdit,
                  decoration: InputDecoration(
                    labelText: 'Slug (латиницей)',
                    hintText: 'ny-party-1',
                    helperText: _isEdit ? 'Slug нельзя изменить' : null,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Описание (необязательно)',
                  ),
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Публичная игра'),
                  subtitle: const Text('Видна другим ведущим в библиотеке'),
                  value: _isPublic,
                  onChanged: _busy
                      ? null
                      : (v) => setState(() => _isPublic = v),
                ),
                const SizedBox(height: 8),
                Text('Плейлист раундов', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Раунды играются по порядку. У каждого раунда свои настройки: '
                  'вопросы, таймеры и очки. Пустые поля — значения по умолчанию.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.festive.snowMuted,
                  ),
                ),
                const SizedBox(height: 8),
                for (var i = 0; i < _rounds.length; i++) _roundCard(theme, i),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _addRound,
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить раунд'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEdit ? 'Сохранить' : 'Создать игру'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roundCard(ThemeData theme, int index) {
    final draft = _rounds[index];
    final info = roundModuleById(draft.module);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('${index + 1}', style: theme.textTheme.titleLarge),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: _busy ? null : () => _pickModule(index),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Модуль',
                        isDense: true,
                      ),
                      child: Text(
                        draft.module.isEmpty
                            ? 'Выбрать модуль…'
                            : info?.title ?? draft.module,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Выше',
                  onPressed: index == 0 || _busy
                      ? null
                      : () => _moveRound(index, -1),
                  icon: const Icon(Icons.arrow_upward, size: 18),
                ),
                IconButton(
                  tooltip: 'Ниже',
                  onPressed: index == _rounds.length - 1 || _busy
                      ? null
                      : () => _moveRound(index, 1),
                  icon: const Icon(Icons.arrow_downward, size: 18),
                ),
                IconButton(
                  tooltip: 'Убрать раунд',
                  onPressed: _busy ? null : () => _removeRound(index),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
            if (draft.customEntry && info == null) ...[
              const SizedBox(height: 8),
              _CustomModuleField(
                key: ValueKey('custom-module-$index'),
                initialId: draft.module,
                enabled: !_busy,
                // setState so the raw-config form switches to the known
                // module's typed fields when a shipped id is typed in.
                onChanged: (v) => setState(() => draft.module = v),
              ),
            ],
            const SizedBox(height: 8),
            RoundConfigForm(
              key: ValueKey('round-$index-${draft.module}'),
              module: draft.module,
              initialConfig: draft.config,
              enabled: !_busy,
              apiClient: widget.apiClient,
              hostToken: widget.store.hostToken,
              onChanged: (config) => draft.config = config,
              onValidityChanged: (valid) => draft.configValid = valid,
            ),
          ],
        ),
      ),
    );
  }
}

/// Manual module id entry for modules this client version doesn't know.
class _CustomModuleField extends StatefulWidget {
  const _CustomModuleField({
    super.key,
    required this.initialId,
    required this.enabled,
    required this.onChanged,
  });

  final String initialId;
  final bool enabled;
  final void Function(String id) onChanged;

  @override
  State<_CustomModuleField> createState() => _CustomModuleFieldState();
}

class _CustomModuleFieldState extends State<_CustomModuleField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialId,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      decoration: const InputDecoration(labelText: 'Id модуля', isDense: true),
      onChanged: widget.onChanged,
    );
  }
}
