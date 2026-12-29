import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/palette.dart';

/// `timer` — {seconds}: cosmetic countdown ring. The server owns real
/// timing; this only animates between authoritative `timer` messages.
class TimerView extends StatefulWidget {
  const TimerView({
    super.key,
    required this.view,
    this.reduceMotion = false,
  });

  final Map<String, dynamic> view;
  final bool reduceMotion;

  @override
  State<TimerView> createState() => _TimerViewState();
}

class _TimerViewState extends State<TimerView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  int get _seconds => (widget.view['seconds'] as num?)?.toInt() ?? 0;

  @override
  void initState() {
    super.initState();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(TimerView oldWidget) {
    super.didUpdateWidget(oldWidget);
    _controller.duration = Duration(
      milliseconds: math.max(1, _seconds) * 1000,
    );
    _syncAnimation();
  }

  void _syncAnimation() {
    if (widget.reduceMotion || _seconds <= 0) {
      _controller.stop();
      _controller.value = 1;
    } else {
      _controller
        ..value = 1
        ..reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final urgent = _seconds <= 5;
    final color = urgent ? AppPalette.santaRed : theme.festive.firGreenBright;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 96,
              height: 96,
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => CustomPaint(
                  painter: _RingPainter(
                    progress: widget.reduceMotion ? 1 : _controller.value,
                    color: color,
                    trackColor: theme.festive.nightOutline,
                  ),
                  child: Center(
                    child: Text(
                      '$_seconds',
                      style: theme.textTheme.headlineMedium
                          ?.copyWith(color: color),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              urgent ? 'Время почти вышло!' : 'Осталось секунд',
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.festive.snowMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
  });

  final double progress;
  final Color color;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 6;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..color = trackColor;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
