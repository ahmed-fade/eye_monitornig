import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// App mark: a confident green tile holding a single eye.
///
/// Animation timeline (plays once per mount when [animate] is true):
///   0 – 50%    the whole mark — tile, eye and sparkle — spins a full circle
///   50 – 100%  then it blinks twice with a playful tilt and a sparkle twinkle
class AppLogo extends StatefulWidget {
  final double size;
  final bool showWordmark;

  /// Runs the spin + wink sequence once on mount. Off by default so logos in
  /// headers stay still; the intro splash turns it on.
  final bool animate;

  /// Total length of the spin + wink sequence.
  final Duration duration;

  /// Called once when [animate] finishes (used by the splash to navigate).
  final VoidCallback? onComplete;

  const AppLogo.mark({
    super.key,
    this.size = 48,
    this.animate = false,
    this.duration = const Duration(milliseconds: 1500),
    this.onComplete,
  }) : showWordmark = false;

  const AppLogo.full({
    super.key,
    this.size = 56,
    this.animate = false,
    this.duration = const Duration(milliseconds: 1500),
    this.onComplete,
  }) : showWordmark = true;

  @override
  State<AppLogo> createState() => _AppLogoState();
}

class _AppLogoState extends State<AppLogo> with SingleTickerProviderStateMixin {
  static const _spinEnd = 0.50;
  static const _close1 = 0.58;
  static const _open1 = 0.70;
  static const _close2 = 0.78;
  static const _open2 = 0.95;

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
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static double _seg(double v, double start, double end, Curve curve) {
    if (end <= start) return 1;
    final t = ((v - start) / (end - start)).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  /// Openness of the eye: 1 = open, ~0.06 = shut.
  /// The opening phase uses `easeOutBack` for a bouncy pop.
  double _lid(double v) {
    if (v < _spinEnd) return 1;
    if (v < _close1) return 1 - 0.94 * _seg(v, _spinEnd, _close1, Curves.easeIn);
    if (v < _open1) return 0.06 + 0.94 * _seg(v, _close1, _open1, Curves.easeOutBack);
    if (v < _close2) return 1 - 0.94 * _seg(v, _open1, _close2, Curves.easeIn);
    if (v < _open2) return 0.06 + 0.94 * _seg(v, _close2, _open2, Curves.easeOutBack);
    return 1;
  }

  /// Playful tilt of the whole mark while winking (peaks around −7.5°).
  double _tilt(double v) {
    if (v <= _spinEnd || v >= 1) return 0;
    final t = (v - _spinEnd) / (1 - _spinEnd);
    return -0.13 * math.sin(t * math.pi);
  }

  /// Full 360° rotation of the whole mark, ease-in-out for a deliberate spin.
  double _spin(double v) {
    if (v >= _spinEnd) return 2 * math.pi;
    return 2 * math.pi * Curves.easeInOutCubic.transform(v / _spinEnd);
  }

  double _sparkle(double v) {
    if (v < _close2) return 0.55;
    final t = _seg(v, _close2, 1, Curves.easeOut);
    return 0.55 + 0.45 * math.sin(t * math.pi).clamp(0.0, 1.0);
  }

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
              spin: _spin(v),
              lid: _lid(v),
              tilt: _tilt(v),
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
    required this.spin,
    required this.lid,
    required this.tilt,
    required this.sparkle,
  });

  final double spin;
  final double lid;
  final double tilt;
  final double sparkle;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final rect = Offset.zero & Size.square(s);
    final center = rect.center;

    // The entire mark — tile, eye, sparkle — turns together.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spin + tilt);
    canvas.translate(-center.dx, -center.dy);

    _paintTile(canvas, rect, s);
    _paintEye(canvas, center, s, lid);
    _paintSparkle(canvas, Offset(s * 0.80, s * 0.20), s * 0.068, sparkle);

    canvas.restore();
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
      old.spin != spin || old.lid != lid || old.tilt != tilt || old.sparkle != sparkle;
}
