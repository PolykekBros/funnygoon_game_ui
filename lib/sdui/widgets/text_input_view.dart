import 'package:material_ui/material_ui.dart';

/// `text_input` — {prompt?, max_length?}: sends `{text: …}` on submit.
class TextInputView extends StatefulWidget {
  const TextInputView({super.key, required this.view, this.onAction});

  final Map<String, dynamic> view;
  final void Function(Map<String, dynamic> payload)? onAction;

  @override
  State<TextInputView> createState() => _TextInputViewState();
}

class _TextInputViewState extends State<TextInputView> {
  final _controller = TextEditingController();
  bool _submitted = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || _submitted) return;
    setState(() => _submitted = true);
    widget.onAction?.call({'text': text});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = widget.view['prompt'] as String? ?? 'Ваш ответ';
    final maxLength = (widget.view['max_length'] as num?)?.toInt();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(prompt,
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              enabled: !_submitted,
              maxLength: maxLength,
              maxLines: 3,
              minLines: 1,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(hintText: 'Введите ответ…'),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _submitted ? null : _submit,
              icon: Icon(_submitted ? Icons.check : Icons.send),
              label: Text(_submitted ? 'Отправлено' : 'Отправить'),
            ),
          ],
        ),
      ),
    );
  }
}
