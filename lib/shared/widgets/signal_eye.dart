import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../../core/theme/app_colors.dart';

/// The app's hero illustration: an almond eye whose iris is an EOG waveform
/// instead of a photographic iris. Used once per screen on a hero banner
/// (dashboard header, splash, auth brand panel) — see design.md section 4.
///
/// This is the larger illustrative companion to [AppLogo]'s small blinking
/// mark, not a replacement for it.
class SignalEye extends StatefulWidget {
  final double size;

  /// Loops a traveling EOG trace through the iris. Off for static/small uses.
  final bool animate;

  const SignalEye({super.key, this.size = 160, this.animate = true});

  @override
  State<SignalEye> createState() => _SignalEyeState();
}

class _SignalEyeState extends State<SignalEye>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void initState() {
    super.initState();
    final reducedMotion =
        SchedulerBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (widget.animate && !reducedMotion) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'EOG signal eye illustration',
      image: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _SignalEyePainter(phase: _controller.value),
        ),
      ),
    );
  }
}

class _SignalEyePainter extends CustomPainter {
  const _SignalEyePainter({required this.phase});

  final double phase;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final hw = s * 0.46;
    final hh = s * 0.30;

    final eye = Path()
      ..moveTo(center.dx - hw, center.dy)
      ..quadraticBezierTo(center.dx, center.dy - 2 * hh, center.dx + hw, center.dy)
      ..quadraticBezierTo(center.dx, center.dy + 2 * hh, center.dx - hw, center.dy)
      ..close();

    canvas.drawPath(eye, Paint()..color = Colors.white.withValues(alpha: 0.96));

    canvas.save();
    canvas.clipPath(eye);

    final irisR = s * 0.27;
    canvas.drawCircle(
      center,
      irisR,
      Paint()
        ..shader = const RadialGradient(
          colors: [AppColors.secondary100, AppColors.secondary300],
        ).createShader(Rect.fromCircle(center: center, radius: irisR)),
    );

    // Concentric calibration rings, like a scope — reads as "instrument", not eye exam.
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.006
      ..color = Colors.white.withValues(alpha: 0.28);
    for (final f in [0.35, 0.58, 0.82]) {
      canvas.drawCircle(center, irisR * f, ringPaint);
    }

    // The EOG waveform trace running through the iris, amber against the teal.
    final tracePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018
      ..strokeCap = StrokeCap.round
      ..color = AppColors.primary200;

    final trace = Path();
    const steps = 48;
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = center.dx - irisR + t * irisR * 2;
      final wave = math.sin((t * 3 * math.pi) + phase * 2 * math.pi) *
          math.sin(t * math.pi); // tapers to 0 at both edges
      final y = center.dy + wave * irisR * 0.46;
      if (i == 0) {
        trace.moveTo(x, y);
      } else {
        trace.lineTo(x, y);
      }
    }
    canvas.drawPath(trace, tracePaint);

    canvas.drawCircle(center, s * 0.045, Paint()..color = AppColors.secondary300);

    canvas.restore();

    // Lid stroke for definition.
    final upper = Path()
      ..moveTo(center.dx - hw, center.dy)
      ..quadraticBezierTo(center.dx, center.dy - 2 * hh, center.dx + hw, center.dy);
    canvas.drawPath(
      upper,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.03
        ..strokeCap = StrokeCap.round
        ..color = AppColors.secondary300,
    );
  }

  @override
  bool shouldRepaint(covariant _SignalEyePainter old) => old.phase != phase;
}
