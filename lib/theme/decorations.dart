import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// Light snowfall overlay for the landing and screen roles.
/// GPU-cheap: one CustomPainter, ~60 flakes, no per-flake widgets.
class Snowfall extends StatefulWidget {
  const Snowfall({super.key, this.flakeCount = 60, this.enabled = true});

  final int flakeCount;
  final bool enabled;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Flake> _flakes;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(31);
    _flakes = List.generate(widget.flakeCount, (_) => _Flake.random(rng));
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
    if (widget.enabled) _controller.repeat();
  }

  @override
  void didUpdateWidget(Snowfall oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.enabled && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SnowPainter(_flakes, _controller.lastElapsedDuration),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Flake {
  _Flake({
    required this.x,
    required this.speed,
    required this.radius,
    required this.drift,
    required this.phase,
    required this.opacity,
  });

  final double x; // 0..1 horizontal anchor
  final double speed; // fall cycles per second
  final double radius;
  final double drift; // horizontal sway amplitude, px
  final double phase; // 0..1 start offset
  final double opacity;

  factory _Flake.random(math.Random rng) => _Flake(
    x: rng.nextDouble(),
    speed: 0.03 + rng.nextDouble() * 0.05,
    radius: 1.2 + rng.nextDouble() * 2.4,
    drift: 8 + rng.nextDouble() * 24,
    phase: rng.nextDouble(),
    opacity: 0.25 + rng.nextDouble() * 0.5,
  );
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.flakes, this.elapsed);

  final List<_Flake> flakes;
  final Duration? elapsed;

  @override
  void paint(Canvas canvas, Size size) {
    final t = (elapsed?.inMilliseconds ?? 0) / 1000.0;
    final paint = Paint()..color = const Color(0xFFF4F7FB);
    for (final f in flakes) {
      final progress = (f.phase + t * f.speed) % 1.0;
      final y = progress * (size.height + 20) - 10;
      final x = f.x * size.width + math.sin(t * 0.8 + f.phase * 6.28) * f.drift;
      paint.color = paint.color.withValues(alpha: f.opacity);
      canvas.drawCircle(Offset(x, y), f.radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) => true;
}

/// A string of softly pulsing garland bulbs along the top edge.
class Garland extends StatefulWidget {
  const Garland({super.key, this.bulbCount = 14, this.animated = true});

  final int bulbCount;
  final bool animated;

  @override
  State<Garland> createState() => _GarlandState();
}

class _GarlandState extends State<Garland>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    if (widget.animated) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bulbs = Theme.of(context).festive.garlandBulbs;
    return IgnorePointer(
      child: SizedBox(
        height: 28,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _GarlandPainter(
              bulbCount: widget.bulbCount,
              colors: bulbs,
              t: widget.animated ? _controller.value : 0.35,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter({
    required this.bulbCount,
    required this.colors,
    required this.t,
  });

  final int bulbCount;
  final List<Color> colors;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final wire = Paint()
      ..color = const Color(0xFF2A3350)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..moveTo(0, 4);
    final step = size.width / bulbCount;
    for (var i = 0; i < bulbCount; i++) {
      final x0 = i * step;
      path.quadraticBezierTo(x0 + step / 2, 18, x0 + step, 4);
    }
    canvas.drawPath(path, wire);

    for (var i = 0; i < bulbCount; i++) {
      final x = (i + 0.5) * step;
      const y = 13.0;
      final color = colors[i % colors.length];
      final pulse =
          0.55 + 0.45 * math.sin((t * 2 * math.pi) + i * 1.1).abs();
      final glow = Paint()
        ..color = color.withValues(alpha: 0.35 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawCircle(Offset(x, y), 6, glow);
      final bulb = Paint()..color = color.withValues(alpha: 0.5 + 0.5 * pulse);
      canvas.drawCircle(Offset(x, y), 3.2, bulb);
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.bulbCount != bulbCount;
}