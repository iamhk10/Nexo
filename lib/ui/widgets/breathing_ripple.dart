import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';

/// Soft concentric circles that expand and fade from the centre.
class BreathingRipple extends StatefulWidget {
  const BreathingRipple({super.key});

  @override
  State<BreathingRipple> createState() => _BreathingRippleState();
}

class _BreathingRippleState extends State<BreathingRipple>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _RipplePainter(_controller, context.isDark),
          ),
        ),
      );
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.animation, this.dark) : super(repaint: animation);

  final Animation<double> animation;
  final bool dark;

  static const _rings = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = math.max(size.shortestSide * 0.62, 120.0);
    for (var i = 0; i < _rings; i++) {
      final t = (animation.value + i / _rings) % 1.0;
      final radius = 44 + (maxRadius - 44) * Curves.easeOutSine.transform(t);
      // Fades in quickly, then out as the ring grows.
      final fade = math.sin(math.pi * math.min(t * 1.6, 1) / 2) * (1 - t);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = NexoColors.glow.withValues(
            alpha: fade * (dark ? 0.13 : 0.11),
          ),
      );
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = NexoColors.blue.withValues(alpha: fade * 0.22),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter oldDelegate) => oldDelegate.dark != dark;
}
