import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/theme/app_colors.dart';

/// Faint, continuously drifting EOG-style trace lines used as a backdrop for
/// brand moments (splash, auth hero panel) so they read as a live instrument
/// at rest instead of an empty wash of color.
class AnimatedWaveformBackground extends StatefulWidget {
  const AnimatedWaveformBackground({super.key});

  @override
  State<AnimatedWaveformBackground> createState() =>
      _AnimatedWaveformBackgroundState();
}

class _AnimatedWaveformBackgroundState
    extends State<AnimatedWaveformBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );

  @override
  void initState() {
    super.initState();
    final reducedMotion = SchedulerBinding
        .instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (!reducedMotion) _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: ClipRect(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _WaveformBackgroundPainter(phase: _controller.value, dark: dark),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _WaveformBackgroundPainter extends CustomPainter {
  const _WaveformBackgroundPainter({required this.phase, required this.dark});

  final double phase;
  final bool dark;

  // yFraction, frequency, speed (cycles over the loop, sign = direction), opacity.
  static const _bands = <(double, double, double, double)>[
    (0.20, 1.6, 1.0, 0.09),
    (0.46, 2.3, -0.7, 0.06),
    (0.74, 1.1, 0.5, 0.08),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final color = dark ? AppColors.secondary50 : AppColors.secondary200;

    for (final (yFraction, freq, speed, opacity) in _bands) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: opacity);

      final path = Path();
      const steps = 90;
      final y = size.height * yFraction;
      for (int i = 0; i <= steps; i++) {
        final t = i / steps;
        final x = t * size.width;
        final wave =
            math.sin((t * freq * 2 * math.pi) + phase * speed * 2 * math.pi);
        final dy = y + wave * size.height * 0.035;
        if (i == 0) {
          path.moveTo(x, dy);
        } else {
          path.lineTo(x, dy);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _WaveformBackgroundPainter old) =>
      old.phase != phase || old.dark != dark;
}
