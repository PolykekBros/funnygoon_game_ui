import 'package:material_ui/material_ui.dart';

/// Submits a numeric answer and a stake; the server validates both.
class BettingControlView extends StatefulWidget {
  const BettingControlView({super.key, required this.view, this.onAction});

  final Map<String, dynamic> view;
  final void Function(Map<String, dynamic> payload)? onAction;

  @override
  State<BettingControlView> createState() => _BettingControlViewState();
}

class _BettingControlViewState extends State<BettingControlView> {
  int? _guess;
  int? _stake;
  bool _submitted = false;

  @override
  Widget build(BuildContext context) {
    final bank = (widget.view['bank'] as num?)?.toInt() ?? 0;
    final min = (widget.view['min'] as num?)?.toInt() ?? 1;
    final max = (widget.view['max_number'] as num?)?.toInt() ?? 1000000000;
    final prompt = widget.view['prompt'] as String?;
    final error = widget.view['error'] as String?;
    final enabled = bank >= min && !_submitted && widget.onAction != null;
    final guess = _guess;
    final stake = _stake;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (prompt != null) Text(prompt),
            Text('Ваш банк: $bank'),
            if (error != null) Text(error),
            if (bank < min) const Text('Недостаточно очков для ставки'),
            TextField(
              enabled: enabled,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Ответ (0–$max)'),
              onChanged: (text) => setState(() => _guess = int.tryParse(text)),
            ),
            TextField(
              enabled: enabled,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Ставка (от $min)'),
              onChanged: (text) => setState(() => _stake = int.tryParse(text)),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: enabled && guess != null && guess >= 0 && guess <= max && stake != null && stake >= min && stake <= bank
                  ? () {
                      setState(() => _submitted = true);
                      widget.onAction?.call({'guess': guess, 'stake': stake});
                    }
                  : null,
              child: Text(_submitted ? 'Ставка отправлена' : 'Поставить'),
            ),
          ],
        ),
      ),
    );
  }
}
