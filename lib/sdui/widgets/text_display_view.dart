import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';

/// `text_display` — {title?, text}: a question, story beat or instruction.
class TextDisplayView extends StatelessWidget {
  const TextDisplayView({super.key, required this.view});

  final Map<String, dynamic> view;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = view['title'] as String?;
    final text = view['text'] as String? ?? '';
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
                style: theme.textTheme.headlineSmall
                    ?.copyWith(color: theme.festive.gold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
            ],
            Text(
              text,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
