import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// App mark: a confident tile holding a single eye.
///
/// Animation (plays once per mount when [animate] is true): the eye opens
/// once from fully closed — a single confident reveal, not a spin or a
/// repeated wink — then holds still.
class AppLogo extends StatefulWidget {
  final double size;
  final bool showWordmark;

  /// Runs the one-time opening reveal on mount. Off by default so logos in
  /// headers stay still; brand moments (splash, auth hero) turn it on.
  final bool animate;

  /// Total length of the opening reveal.
  final Duration duration;

  /// Called once when [animate] finishes.
  final VoidCallback? onComplete;

  const AppLogo.mark({
    super.key,
    this.size = 48,
    this.animate = false,
    this.duration = const Duration(milliseconds: 650),
    this.onComplete,
  }) : showWordmark = false;

  const AppLogo.full({
    super.key,
    this.size = 56,
    this.animate = false,
    this.duration = const Duration(milliseconds: 650),
    this.onComplete,
  }) : showWordmark = true;

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) {
      _controller.forward().whenComplete(() {
        if (mounted) widget.onComplete?.call();
      });
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Openness of the eye: 1 = open, ~0.06 = shut. A single bouncy pop open.
  double _lid(double v) => 0.06 + 0.94 * Curves.easeOutBack.transform(v);

  double _sparkle(double v) => 0.15 + 0.85 * Curves.easeOut.transform(v);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mark = Semantics(
      label: 'Eye Monitoring logo',
      image: true,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final v = _controller.value;
          return CustomPaint(
            size: Size.square(widget.size),
            painter: _EyeLogoPainter(
              lid: _lid(v),
              sparkle: _sparkle(v),
            ),
          );
        },
      ),
    );

    if (!widget.showWordmark) return mark;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(height: AppSpacing.sm),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Eye Monitoring',
            maxLines: 1,
            style: AppTypography.heading2(color: theme.colorScheme.onSurface),
          ),
        ),
      ],
    );
  }
}

class _EyeLogoPainter extends CustomPainter {
  const _EyeLogoPainter({
    required this.lid,
    required this.sparkle,
  });

  final double lid;
  final double sparkle;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & Size.square(s);
    final center = rect.center;

    _paintTile(canvas, rect, s);
    _paintEye(canvas, center, s, lid);
    _paintSparkle(canvas, Offset(s * 0.80, s * 0.20), s * 0.068, sparkle);
  }

  void _paintTile(Canvas canvas, Rect rect, double s) {
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(s * 0.30));

    // Flat, grounded green: a touch of tone from top to bottom, no gloss.
    final bg = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [AppColors.primary100, AppColors.primary200],
      ).createShader(rect);
    canvas.drawRRect(rrect, bg);

    // Hairline inner highlight — a quiet crafted detail, not a border.
    canvas.save();
    canvas.clipRRect(rrect);
    canvas.drawRRect(
      rrect.deflate(s * 0.03),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.018
        ..color = Colors.white.withValues(alpha: 0.32),
    );
    canvas.restore();
  }

  void _paintEye(Canvas canvas, Offset c, double s, double openness) {
    final hw = s * 0.31; // half width
    final hh = s * 0.21; // half height when fully open

    // Corners stay fixed; the lids travel. When shut the upper lid keeps a
    // gentle arch, so the closed eye reads as a drawn lash line, not a slit.
    final upperPeak = hh * (0.35 + 0.65 * openness);
    final lowerPeak = hh * openness;

    final upper = Path()
      ..moveTo(c.dx - hw, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - 2 * upperPeak, c.dx + hw, c.dy);

    final eye = Path()
      ..moveTo(c.dx - hw, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - 2 * upperPeak, c.dx + hw, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + 2 * lowerPeak, c.dx - hw, c.dy)
      ..close();

    canvas.drawPath(eye, Paint()..color = Colors.white.withValues(alpha: 0.97));

    if (openness > 0.2) {
      canvas.save();
      canvas.clipPath(eye);

      final irisR = s * 0.145;
      final iris = Paint()
        ..shader = const RadialGradient(
          colors: [AppColors.primary200, AppColors.primary300],
        ).createShader(Rect.fromCircle(center: c, radius: irisR));
      canvas.drawCircle(c, irisR, iris);

      canvas.drawCircle(c, s * 0.068, Paint()..color = AppColors.secondary300);

      canvas.drawCircle(
        Offset(c.dx - irisR * 0.36, c.dy - irisR * 0.38),
        s * 0.030,
        Paint()..color = Colors.white.withValues(alpha: 0.95),
      );
      canvas.drawCircle(
        Offset(c.dx + irisR * 0.40, c.dy + irisR * 0.36),
        s * 0.014,
        Paint()..color = Colors.white.withValues(alpha: 0.45),
      );

      canvas.restore();
    }

    // Upper lash line: the one deliberate stroke that gives the eye character.
    canvas.drawPath(
      upper,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.052
        ..strokeCap = StrokeCap.round
        ..color = AppColors.secondary300,
    );

    _paintLashes(canvas, c, s, openness, upperPeak, hw);
  }

  /// Three short lashes fanning off the outer (right) corner of the lid.
  void _paintLashes(
    Canvas canvas,
    Offset c,
    double s,
    double openness,
    double upperPeak,
    double hw,
  ) {
    if (openness < 0.4) return;

    final p0 = Offset(c.dx - hw, c.dy);
    final ctrl = Offset(c.dx, c.dy - 2 * upperPeak);
    final p1 = Offset(c.dx + hw, c.dy);

    // t along the lid, fan angle (radians, outward), length as a share of s.
    const spots = <(double, double, double)>[
      (0.58, 0.35, 0.058),
      (0.72, 0.55, 0.074),
      (0.86, 0.75, 0.060),
    ];

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.secondary300;

    for (final (t, fan, lenShare) in spots) {
      final base = _quadAt(p0, ctrl, p1, t);
      final tangent = _quadTangent(p0, ctrl, p1, t);
      // Outward normal (up), then fan it towards the corner.
      final normal = Offset(tangent.dy, -tangent.dx);
      final dir = Offset(
        normal.dx * math.cos(fan) - normal.dy * math.sin(fan),
        normal.dx * math.sin(fan) + normal.dy * math.cos(fan),
      );

      final len = s * lenShare;
      final tip = base + dir * len;
      final bend = base + dir * (len * 0.55) + tangent * (len * 0.22);

      paint.strokeWidth = s * 0.028;
      canvas.drawPath(
        Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy),
        paint,
      );
    }
  }

  static Offset _quadAt(Offset p0, Offset c, Offset p1, double t) {
    final u = 1 - t;
    return p0 * (u * u) + c * (2 * u * t) + p1 * (t * t);
  }

  static Offset _quadTangent(Offset p0, Offset c, Offset p1, double t) {
    final u = 1 - t;
    final d = (c - p0) * (2 * u) + (p1 - c) * (2 * t);
    final mag = d.distance;
    return mag == 0 ? const Offset(1, 0) : Offset(d.dx / mag, d.dy / mag);
  }

  void _paintSparkle(Canvas canvas, Offset c, double r, double opacity) {
    final inner = r * 0.34;
    final star = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + inner, c.dy - inner, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + inner, c.dy + inner, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - inner, c.dy + inner, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - inner, c.dy - inner, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(
      star,
      Paint()..color = Colors.white.withValues(alpha: opacity.clamp(0.0, 1.0)),
    );
  }

  @override
  bool shouldRepaint(covariant _EyeLogoPainter old) =>
      old.lid != lid || old.sparkle != sparkle;
}
