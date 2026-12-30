import 'package:material_ui/material_ui.dart';

import '../../api/api_client.dart';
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
    final imageUrl = view['image_url'];
    final uri = imageUrl is String ? Uri.tryParse(imageUrl) : null;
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
            if (imageUrl == 'builtin:snowman')
              const Text('⛄', textAlign: TextAlign.center, style: TextStyle(fontSize: 128))
            else if (imageUrl != null)
              if (uri != null &&
                  (uri.scheme == 'https' ||
                      (uri.scheme == 'http' && uri.host == Uri.parse(ApiClient.defaultBaseUrl).host)) &&
                  uri.host.isNotEmpty &&
                  uri.userInfo.isEmpty)
                Image.network(
                  uri.toString(),
                  height: 300,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Text('Не удалось загрузить картинку.'),
                )
              else
                const Text('Для картинки требуется ссылка HTTPS.'),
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
