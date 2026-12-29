import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';

/// `betting_control` — {min, max, bank}: pick a side (a/b) and a stake,
/// then send `{stake, guess: "a"|"b"}`. The server validates the bank.
class BettingControlView extends StatefulWidget {
  const BettingControlView({super.key, required this.view, this.onAction});

  final Map<String, dynamic> view;
  final void Function(Map<String, dynamic> payload)? onAction;

  @override
  State<BettingControlView> createState() => _BettingControlViewState();
}

class _BettingControlViewState extends State<BettingControlView> {
  String? _side;
  double? _stake;
  bool _submitted = false;

  int get _min => (widget.view['min'] as num?)?.toInt() ?? 0;
  int get _max => (widget.view['max'] as num?)?.toInt() ?? _min;
  int get _bank => (widget.view['bank'] as num?)?.toInt() ?? 0;

  double get _effectiveStake =>
      (_stake ?? _min.toDouble()).clamp(_min.toDouble(), _max.toDouble());

  void _submit() {
    final side = _side;
    if (side == null || _submitted || _max < _min) return;
    setState(() => _submitted = true);
    widget.onAction?.call({'stake': _effectiveStake.round(), 'guess': side});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canBet = _max >= _min && _bank >= _min;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ваш банк: $_bank',
                style: theme.textTheme.titleMedium
                    ?.copyWith(color: theme.festive.gold),
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _SideButton(
                    label: 'Вариант А',
                    selected: _side == 'a',
                    enabled: !_submitted && canBet,
                    onTap: () => setState(() => _side = 'a'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SideButton(
                    label: 'Вариант Б',
                    selected: _side == 'b',
                    enabled: !_submitted && canBet,
                    onTap: () => setState(() => _side = 'b'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Ставка: ${_effectiveStake.round()} ($_min–$_max)',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center),
            Slider(
              value: _effectiveStake,
              min: _min.toDouble(),
              max: math.max(_min.toDouble(), _max.toDouble()),
              divisions: _max > _min ? _max - _min : null,
              label: '${_effectiveStake.round()}',
              onChanged: _submitted || !canBet
                  ? null
                  : (value) => setState(() => _stake = value),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed:
                  _submitted || !canBet || _side == null ? null : _submit,
              icon: Icon(_submitted ? Icons.check : Icons.casino_outlined),
              label: Text(_submitted ? 'Ставка принята' : 'Поставить'),
            ),
            if (!canBet) ...[
              const SizedBox(height: 8),
              Text(
                'Недостаточно очков для ставки',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.festive.snowMuted),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    if (selected) {
      return FilledButton(onPressed: enabled ? onTap : null, child: Text(label));
    }
    return OutlinedButton(onPressed: enabled ? onTap : null, child: Text(label));
  }
}
