import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

/// Hand-drawn style reveal of a word: each letter pops in one after another,
/// strung together by a single flowing stroke that draws itself underneath
/// them as it goes — a warm, personal first-run moment instead of a static
/// logotype.
class WelcomeReveal extends StatefulWidget {
  final String word;
  final double fontSize;
  final bool animate;
  final Duration duration;
  final VoidCallback? onComplete;

  const WelcomeReveal({
    super.key,
    this.word = 'WELCOME',
    this.fontSize = 56,
    this.animate = true,
    this.duration = const Duration(milliseconds: 1900),
    this.onComplete,
  });

  @override
  State<WelcomeReveal> createState() => _WelcomeRevealState();
}

class _WelcomeRevealState extends State<WelcomeReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  late _WordMetrics _metrics;

  @override
  void initState() {
    super.initState();
    _metrics = _WordMetrics.layout(widget.word, _letterStyle());
    if (widget.animate) {
      _controller.forward().whenComplete(() {
        if (mounted) widget.onComplete?.call();
      });
    } else {
      _controller.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant WelcomeReveal old) {
    super.didUpdateWidget(old);
    if (old.word != widget.word || old.fontSize != widget.fontSize) {
      _metrics = _WordMetrics.layout(widget.word, _letterStyle());
    }
  }

  TextStyle _letterStyle() => TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w800,
        letterSpacing: widget.fontSize * 0.035,
        height: 1,
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.word,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          size: Size(_metrics.width, _metrics.height * 1.6),
          painter: _WelcomePainter(metrics: _metrics, progress: _controller.value),
        ),
      ),
    );
  }
}

class _WordMetrics {
  const _WordMetrics({
    required this.letters,
    required this.xOffsets,
    required this.letterWidths,
    required this.width,
    required this.height,
    required this.style,
  });

  final List<String> letters;
  final List<double> xOffsets;
  final List<double> letterWidths;
  final double width;
  final double height;
  final TextStyle style;

  static _WordMetrics layout(String word, TextStyle style) {
    final letters = word.split('');
    final xOffsets = <double>[];
    final widths = <double>[];
    double x = 0;
    double maxHeight = 0;
    for (final letter in letters) {
      final tp = TextPainter(
        text: TextSpan(text: letter, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      xOffsets.add(x);
      widths.add(tp.width);
      x += tp.width + style.letterSpacing!;
      if (tp.height > maxHeight) maxHeight = tp.height;
    }
    final totalWidth = letters.isEmpty ? 0.0 : x - style.letterSpacing!;
    return _WordMetrics(
      letters: letters,
      xOffsets: xOffsets,
      letterWidths: widths,
      width: totalWidth,
      height: maxHeight,
      style: style,
    );
  }
}

class _WelcomePainter extends CustomPainter {
  _WelcomePainter({required this.metrics, required this.progress});

  final _WordMetrics metrics;
  final double progress;

  // The connecting stroke finishes drawing at this fraction of the timeline;
  // the rest is left for a small finishing flourish.
  static const _strokeSpan = 0.72;
  // How much of the timeline each letter takes to pop in once the stroke
  // reaches it.
  static const _letterPop = 0.16;

  @override
  void paint(Canvas canvas, Size size) {
    final n = metrics.letters.length;
    if (n == 0) return;

    final topInset = size.height - metrics.height;
    final connectY = topInset * 0.55;

    final points = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(metrics.xOffsets[i] + metrics.letterWidths[i] / 2, connectY),
    ];

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final prev = points[i - 1];
      final curr = points[i];
      final bump = (i.isEven ? -1 : 1) * metrics.height * 0.1;
      final mid = Offset((prev.dx + curr.dx) / 2, (prev.dy + curr.dy) / 2 + bump);
      path.quadraticBezierTo(mid.dx, mid.dy, curr.dx, curr.dy);
    }

    final gradient = LinearGradient(
      colors: [AppColors.primary200, AppColors.secondary200],
    ).createShader(path.getBounds());

    final pathMetric = path.computeMetrics().first;
    final strokeProgress = (progress / _strokeSpan).clamp(0.0, 1.0);
    final drawnLength = pathMetric.length * strokeProgress;
    if (drawnLength > 0) {
      final drawnPath = pathMetric.extractPath(0, drawnLength);
      canvas.drawPath(
        drawnPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = metrics.style.fontSize! * 0.032
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = gradient,
      );

      // A little traveling tip while the stroke is still being drawn.
      if (strokeProgress < 1) {
        final tangent = pathMetric.getTangentForOffset(drawnLength);
        if (tangent != null) {
          canvas.drawCircle(
            tangent.position,
            metrics.style.fontSize! * 0.045,
            Paint()..color = AppColors.secondary200,
          );
        }
      }
    }

    // Letters pop in, each staggered roughly to when the stroke reaches it.
    for (var i = 0; i < n; i++) {
      final letterStart = n > 1 ? (i / (n - 1)) * _strokeSpan : 0.0;
      final letterEnd = (letterStart + _letterPop).clamp(0.0, 1.0);
      final span = letterEnd - letterStart;
      final t = span <= 0
          ? 1.0
          : ((progress - letterStart) / span).clamp(0.0, 1.0);
      if (t <= 0) continue;

      final opacity = Curves.easeOut.transform(t);
      final scale = 0.5 + 0.5 * Curves.easeOutBack.transform(t);

      final color = Color.lerp(
        AppColors.primary300,
        AppColors.secondary200,
        n > 1 ? i / (n - 1) : 0,
      )!
          .withValues(alpha: opacity);

      final tp = TextPainter(
        text: TextSpan(text: metrics.letters[i], style: metrics.style.copyWith(color: color)),
        textDirection: TextDirection.ltr,
      )..layout();

      final cx = metrics.xOffsets[i] + metrics.letterWidths[i] / 2;
      final cy = topInset + metrics.height / 2;
      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(scale);
      canvas.translate(-cx, -cy);
      tp.paint(canvas, Offset(metrics.xOffsets[i], topInset));
      canvas.restore();
    }

    // A small twinkle once the word has fully landed.
    final flourishT = ((progress - _strokeSpan) / (1 - _strokeSpan)).clamp(0.0, 1.0);
    if (flourishT > 0) {
      final opacity = (1 - (flourishT - 0.5).abs() * 2).clamp(0.0, 1.0);
      final r = metrics.style.fontSize! * 0.05;
      final c = Offset(metrics.width + r * 1.8, topInset + metrics.height * 0.22);
      _paintSparkle(canvas, c, r, opacity);
    }
  }

  void _paintSparkle(Canvas canvas, Offset c, double r, double opacity) {
    if (opacity <= 0) return;
    final inner = r * 0.34;
    final star = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx + inner, c.dy - inner, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx + inner, c.dy + inner, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx - inner, c.dy + inner, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx - inner, c.dy - inner, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(star, Paint()..color = AppColors.secondary200.withValues(alpha: opacity));
  }

  @override
  bool shouldRepaint(covariant _WelcomePainter old) =>
      old.progress != progress || old.metrics != metrics;
}
