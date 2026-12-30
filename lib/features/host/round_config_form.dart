import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';
import '../../api/api_client.dart';
import 'round_modules.dart';

/// Form-based editor for one round's `config`. Known modules get typed
/// controls (question fields, question list, scoring, toggles);
/// unknown modules fall back to a raw JSON editor. The client only builds
/// the config object — all game logic stays in the server's Lua rounds.
class RoundConfigForm extends StatefulWidget {
  const RoundConfigForm({
    super.key,
    required this.module,
    required this.initialConfig,
    required this.onChanged,
    this.onValidityChanged,
    this.enabled = true,
    this.apiClient,
    this.hostToken,
  });

  /// Empty string = no module picked yet.
  final String module;
  final Map<String, dynamic> initialConfig;

  /// Called on every edit with the freshly built config. For unknown
  /// modules with malformed JSON the last valid config is kept and
  /// [onValidityChanged] reports `false`.
  final void Function(Map<String, dynamic> config) onChanged;

  /// Validity of the raw JSON fallback (always true for known modules).
  final void Function(bool valid)? onValidityChanged;
  final bool enabled;
  final ApiClient? apiClient;
  final String? hostToken;

  @override
  State<RoundConfigForm> createState() => _RoundConfigFormState();
}

class _RoundConfigFormState extends State<RoundConfigForm> {
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _toggles = {};
  List<TextEditingController> _questions = [];
  final _questionOptions = <List<TextEditingController>>[];
  bool get _hasAnswerOptions => widget.module == 'guess_the_answer';
  bool _customQuestions = false;
  TextEditingController? _optionA;
  TextEditingController? _optionB;
  TextEditingController? _rawJson;
  bool _rawInvalid = false;
  Map<String, dynamic> _lastValidRaw = const {};
  bool _uploadingImages = false;
  String? _uploadError;

  RoundModuleInfo? get _info => roundModuleById(widget.module);

  @override
  void initState() {
    super.initState();
    _initFromConfig();
  }

  @override
  void didUpdateWidget(RoundConfigForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.module != widget.module) {
      _disposeControllers();
      _initFromConfig();
    }
  }

  void _initFromConfig() {
    final config = widget.initialConfig;
    final info = _info;
    if (info != null) {
      _initKnown(info, config);
    } else {
      _initRaw(config);
    }
  }

  void _initKnown(RoundModuleInfo info, Map<String, dynamic> config) {
    if (widget.module == 'new_year_challenge') {
      _controllers['images'] = TextEditingController(
        text: ((config['images'] as List?) ?? const [])
            .whereType<String>()
            .join('\n'),
      );
    }
    for (final field in info.fields) {
      switch (field.kind) {
        case RoundFieldKind.question:
        case RoundFieldKind.text:
          _controllers[field.configKey!] = TextEditingController(
            text: config[field.configKey] as String? ?? '',
          );
        case RoundFieldKind.score:
        case RoundFieldKind.number:
          final value = _readNumber(config, field);
          _controllers[_numberKey(field)] = TextEditingController(
            text: value?.toString() ?? '',
          );
        case RoundFieldKind.toggle:
          _toggles[field.configKey!] =
              config[field.configKey] as bool? ??
              (field.defaultValue as bool? ?? true);
        case RoundFieldKind.questions:
        case RoundFieldKind.bettingOptions:
          break;
      }
    }
    final existing = ((config['questions'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    _customQuestions = existing.isNotEmpty;
    if (existing.isNotEmpty) {
      for (final q in existing) {
        _appendQuestion(q);
      }
    } else {
      for (final text in info.defaultQuestions) {
        _appendQuestion({'text': text});
      }
      if (_hasAnswerOptions) _appendQuestion();
    }
    final options = ((config['options'] as List?) ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    String optionLabel(int i, String fallback) => i < options.length
        ? options[i]['label'] as String? ?? fallback
        : fallback;
    _optionA = TextEditingController(text: optionLabel(0, 'Мандарины'));
    _optionB = TextEditingController(text: optionLabel(1, 'Конфеты'));
  }

  void _initRaw(Map<String, dynamic> config) {
    _rawJson = TextEditingController(
      text: config.isEmpty
          ? ''
          : const JsonEncoder.withIndent('  ').convert(config),
    );
    _rawInvalid = false;
    _lastValidRaw = config;
  }

  void _disposeControllers() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    _toggles.clear();
    for (final c in _questions) {
      c.dispose();
    }
    _questions = [];
    for (final options in _questionOptions) {
      for (final controller in options) {
        controller.dispose();
      }
    }
    _questionOptions.clear();
    _optionA?.dispose();
    _optionA = null;
    _optionB?.dispose();
    _optionB = null;
    _rawJson?.dispose();
    _rawJson = null;
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  static String _numberKey(RoundField field) => switch (field.kind) {
    RoundFieldKind.score => 'scoring.${field.scoringKey}',
    _ => field.configKey!,
  };

  static int? _readNumber(Map<String, dynamic> config, RoundField field) {
    final raw = switch (field.kind) {
      RoundFieldKind.score =>
        (config['scoring'] as Map<String, dynamic>?)?[field.scoringKey],
      _ => config[field.configKey],
    };
    return raw is num ? raw.toInt() : null;
  }

  /// Builds the config from the form; defaults are omitted so the server
  /// keeps owning them.
  Map<String, dynamic> _buildConfig() {
    final info = _info;
    if (info == null) return _lastValidRaw;
    final config = <String, dynamic>{};
    final scoring = <String, dynamic>{};
    for (final field in info.fields) {
      switch (field.kind) {
        case RoundFieldKind.question:
        case RoundFieldKind.text:
          final text = _controllers[field.configKey!]!.text.trim();
          if (text.isNotEmpty && text != field.defaultValue) {
            config[field.configKey!] = text;
          }
          if (widget.module == 'new_year_challenge') {
            final imageText = _controllers['images']?.text ?? '';
            final images = imageText
                .split('\n')
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toList();
            if (images.isNotEmpty) config['images'] = images;
          }
        case RoundFieldKind.score:
        case RoundFieldKind.number:
          final text = _controllers[_numberKey(field)]!.text.trim();
          if (text.isEmpty) break;
          final value = int.tryParse(text);
          if (value == null || value == field.defaultValue) break;
          switch (field.kind) {
            case RoundFieldKind.score:
              scoring[field.scoringKey!] = value;
            default:
              config[field.configKey!] = value;
          }
        case RoundFieldKind.toggle:
          final value = _toggles[field.configKey!]!;
          if (value != field.defaultValue) config[field.configKey!] = value;
        case RoundFieldKind.questions:
          if (_customQuestions) {
            final questions = [
              for (var i = 0; i < _questions.length; i++)
                if (_hasAnswerOptions || _questions[i].text.trim().isNotEmpty)
                  {
                    'text': _questions[i].text.trim(),
                    if (_hasAnswerOptions)
                      'options': [
                        for (final c in _questionOptions[i]) c.text.trim(),
                      ],
                  },
            ];
            if (questions.isNotEmpty) config['questions'] = questions;
          }
        case RoundFieldKind.bettingOptions:
          final a = _optionA!.text.trim();
          final b = _optionB!.text.trim();
          if (a.isNotEmpty && b.isNotEmpty) {
            config['options'] = [
              {'id': 'a', 'label': a},
              {'id': 'b', 'label': b},
            ];
          }
      }
    }
    if (scoring.isNotEmpty) config['scoring'] = scoring;
    return config;
  }

  void _changed() {
    widget.onChanged(_buildConfig());
    setState(() {});
  }

  Future<void> _pickImages() async {
    final token = widget.hostToken;
    final client = widget.apiClient;
    if (token == null || client == null || _uploadingImages) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );
    if (picked == null || picked.files.isEmpty) return;
    final files = <http.MultipartFile>[];
    for (final file in picked.files) {
      final Uint8List? bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) {
        setState(
          () => _uploadError = 'Не удалось прочитать файл ${file.name}.',
        );
        return;
      }
      final extension = file.name.split('.').last.toLowerCase();
      final mime = switch (extension) {
        'png' => MediaType('image', 'png'),
        'jpg' || 'jpeg' => MediaType('image', 'jpeg'),
        'webp' => MediaType('image', 'webp'),
        'gif' => MediaType('image', 'gif'),
        _ => null,
      };
      files.add(
        http.MultipartFile.fromBytes(
          'files',
          bytes,
          filename: file.name,
          contentType: mime,
        ),
      );
    }
    setState(() {
      _uploadingImages = true;
      _uploadError = null;
    });
    try {
      final urls = await client.uploadImages(token: token, files: files);
      final resolved = urls.map(client.resolveUrl).toList();
      final controller = _controllers['images']!;
      controller.text = [
        ...controller.text.split('\n').where((e) => e.trim().isNotEmpty),
        ...resolved,
      ].join('\n');
      _changed();
    } catch (error) {
      setState(() => _uploadError = 'Не удалось загрузить картинки: $error');
    } finally {
      if (mounted) setState(() => _uploadingImages = false);
    }
  }

  void _addQuestion() {
    _appendQuestion();
    _changed();
  }

  void _appendQuestion([Map<String, dynamic> question = const {}]) {
    _questions.add(TextEditingController(text: question['text'] as String?));
    if (!_hasAnswerOptions) return;
    final options = question['options'];
    _questionOptions.add([
      for (var i = 0; i < 3; i++)
        TextEditingController(
          text: options is List && i < options.length && options[i] is String
              ? options[i] as String
              : '',
        ),
    ]);
  }

  void _removeQuestion(int index) {
    _questions.removeAt(index).dispose();
    if (_hasAnswerOptions) {
      for (final controller in _questionOptions.removeAt(index)) {
        controller.dispose();
      }
    }
    _changed();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.module.isEmpty) return const SizedBox.shrink();
    final info = _info;
    if (info == null) return _rawJsonEditor(theme);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          info.description,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.festive.snowMuted,
          ),
        ),
        const SizedBox(height: 8),
        for (final field in info.fields) ...[
          _field(theme, field),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _field(ThemeData theme, RoundField field) {
    if (widget.module == 'new_year_challenge' &&
        field.configKey == 'image_url') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: widget.enabled && !_uploadingImages ? _pickImages : null,
            icon: _uploadingImages
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              _uploadingImages
                  ? 'Загружаем картинки…'
                  : 'Выбрать несколько картинок',
            ),
          ),
          TextField(
            controller: _controllers['images'],
            enabled: widget.enabled,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Картинки по порядку (URL, по одной на строку)',
              isDense: true,
            ),
            onChanged: (_) => _changed(),
          ),
          if (_uploadError != null)
            Text(
              _uploadError!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
        ],
      );
    }
    switch (field.kind) {
      case RoundFieldKind.question:
      case RoundFieldKind.text:
        return TextField(
          controller: _controllers[field.configKey!],
          enabled: widget.enabled,
          maxLines: null,
          minLines: 1,
          decoration: InputDecoration(
            labelText: field.label,
            hintText: field.defaultValue as String? ?? field.hint,
            helperText: field.hint,
            isDense: true,
          ),
          onChanged: (_) => _changed(),
        );
      case RoundFieldKind.score:
      case RoundFieldKind.number:
        return TextField(
          controller: _controllers[_numberKey(field)],
          enabled: widget.enabled,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: field.label,
            hintText: field.defaultValue?.toString(),
            isDense: true,
          ),
          onChanged: (_) => _changed(),
        );
      case RoundFieldKind.toggle:
        return SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(field.label),
          subtitle: field.hint == null ? null : Text(field.hint!),
          value: _toggles[field.configKey!]!,
          onChanged: widget.enabled
              ? (v) {
                  _toggles[field.configKey!] = v;
                  _changed();
                }
              : null,
        );
      case RoundFieldKind.questions:
        return _questionsEditor(theme, field);
      case RoundFieldKind.bettingOptions:
        return Row(
          children: [
            Expanded(
              child: TextField(
                controller: _optionA,
                enabled: widget.enabled,
                decoration: const InputDecoration(
                  labelText: 'Вариант 1',
                  isDense: true,
                ),
                onChanged: (_) => _changed(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _optionB,
                enabled: widget.enabled,
                decoration: const InputDecoration(
                  labelText: 'Вариант 2',
                  isDense: true,
                ),
                onChanged: (_) => _changed(),
              ),
            ),
          ],
        );
    }
  }

  Widget _questionsEditor(ThemeData theme, RoundField field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          title: Text(field.label),
          subtitle: Text(
            _customQuestions
                ? (field.hint ?? '')
                : 'Сейчас используются стандартные вопросы модуля',
          ),
          value: _customQuestions,
          onChanged: widget.enabled
              ? (v) {
                  _customQuestions = v;
                  _changed();
                }
              : null,
        ),
        if (_customQuestions) ...[
          for (var i = 0; i < _questions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              key: ObjectKey(_questions[i]),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _questions[i],
                          enabled: widget.enabled,
                          maxLines: null,
                          minLines: 1,
                          decoration: InputDecoration(
                            labelText: 'Вопрос ${i + 1}',
                            isDense: true,
                          ),
                          onChanged: (_) => _changed(),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Убрать вопрос',
                        onPressed: widget.enabled && _questions.length > 1
                            ? () => _removeQuestion(i)
                            : null,
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ],
                  ),
                  if (_hasAnswerOptions)
                    for (var j = 0; j < 3; j++)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextField(
                          controller: _questionOptions[i][j],
                          enabled: widget.enabled,
                          decoration: InputDecoration(
                            labelText: 'Вариант ${j + 1} к вопросу ${i + 1}',
                            isDense: true,
                          ),
                          onChanged: (_) => _changed(),
                        ),
                      ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: widget.enabled ? _addQuestion : null,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Добавить вопрос'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _rawJsonEditor(ThemeData theme) {
    return TextField(
      controller: _rawJson,
      enabled: widget.enabled,
      maxLines: null,
      minLines: 1,
      style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
      decoration: InputDecoration(
        labelText: 'Config (JSON, необязательно)',
        hintText: '{"scoring": {"points": 100}}',
        isDense: true,
        errorText: _rawInvalid ? 'Некорректный JSON' : null,
      ),
      onChanged: (_) {
        final raw = _rawJson!.text.trim();
        var invalid = false;
        if (raw.isEmpty) {
          _lastValidRaw = const {};
        } else {
          try {
            final decoded = jsonDecode(raw);
            if (decoded is Map<String, dynamic>) {
              _lastValidRaw = decoded;
            } else {
              invalid = true;
            }
          } on FormatException {
            invalid = true;
          }
        }
        setState(() => _rawInvalid = invalid);
        widget.onValidityChanged?.call(!invalid);
        _changed();
      },
    );
  }
}
