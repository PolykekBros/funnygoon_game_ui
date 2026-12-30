import 'package:material_ui/material_ui.dart';

/// `button_grid` — {buttons: [{id, label}]}: sends `{choice: id}` on tap.
/// Used for voting (choice = owner id) and truth/lie picks.
class ButtonGridView extends StatefulWidget {
  const ButtonGridView({
    super.key,
    required this.view,
    this.onAction,
    this.lockAfterChoice = true,
  });

  final Map<String, dynamic> view;
  final void Function(Map<String, dynamic> payload)? onAction;
  final bool lockAfterChoice;

  @override
  State<ButtonGridView> createState() => _ButtonGridViewState();
}

class _ButtonGridViewState extends State<ButtonGridView> {
  String? _chosen;

  @override
  Widget build(BuildContext context) {
    final title = widget.view['title'] as String?;
    final text = widget.view['text'];
    final rawButtons = widget.view['buttons'];
    // Legacy servers encode an empty Lua table as an empty JSON object.
    final buttons = switch (rawButtons) {
      List<Object?> entries =>
        entries.whereType<Map<String, dynamic>>().toList(),
      Map(isEmpty: true) => const <Map<String, dynamic>>[],
      null => const <Map<String, dynamic>>[],
      _ => null,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null && title.isNotEmpty) ...[
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
            ],
            if (text is String && text.isNotEmpty) ...[
              Text(text),
              const SizedBox(height: 16),
            ],
            if (buttons == null)
              const Text('Не удалось загрузить варианты ответа.')
            else if (buttons.isEmpty)
              const Text('Нет доступных вариантов ответа.')
            else
              for (final button in buttons) ...[
                _ChoiceButton(
                  label: button['label'] as String? ?? '',
                  selected: _chosen == button['id'],
                  locked: _chosen != null || widget.onAction == null,
                  onTap: () {
                    if (_chosen != null) return;
                    if (widget.lockAfterChoice) {
                      setState(() => _chosen = button['id'] as String?);
                    }
                    widget.onAction?.call({'choice': button['id']});
                  },
                ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    required this.label,
    required this.selected,
    required this.locked,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return FilledButton.icon(
        onPressed: null,
        icon: const Icon(Icons.check),
        label: Text(label),
      );
    }
    return OutlinedButton(
      onPressed: locked ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}
