import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/animated_waveform_background.dart';
import '../../../shared/widgets/welcome_reveal.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  bool _navigated = false;
  bool _reducedMotionScheduled = false;
  bool _showTagline = false;

  @override
  void initState() {
    super.initState();
    _fade.forward();
  }

  void _onWelcomeComplete() {
    if (!mounted) return;
    setState(() => _showTagline = true);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted) _finish();
      }),
    );
  }

  void _finish() {
    if (_navigated || !mounted) return;
    _navigated = true;
    context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    if (reduceMotion && !_reducedMotionScheduled) {
      _reducedMotionScheduled = true;
      _showTagline = true;
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (mounted) _finish();
        }),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.primary0, theme.colorScheme.surface],
              ),
            ),
          ),
          const Positioned.fill(child: AnimatedWaveformBackground()),
          const _GlowBlob(
            alignment: Alignment(-1.15, -1.1),
            diameter: 260,
            color: AppColors.primary100,
          ),
          const _GlowBlob(
            alignment: Alignment(1.2, 1.15),
            diameter: 320,
            color: AppColors.secondary100,
          ),
          SafeArea(
            child: Center(
              child: FadeTransition(
                opacity: _fade,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Hello there,',
                        textAlign: TextAlign.center,
                        style: AppTypography.bodyLarge(
                          color: theme.colorScheme.onSurfaceVariant,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      WelcomeReveal(
                        fontSize: 52,
                        animate: !reduceMotion,
                        onComplete: _onWelcomeComplete,
                      ),
                      const SizedBox(height: AppSpacing.xxl),
                      AnimatedSlide(
                        offset: _showTagline ? Offset.zero : const Offset(0, 0.15),
                        duration: const Duration(milliseconds: 500),
                        curve: Curves.easeOut,
                        child: AnimatedOpacity(
                          opacity: _showTagline ? 1 : 0,
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOut,
                          child: Text(
                            "We're glad you're here. Track eye activity with confidence.",
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyLarge(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A soft, borderless glow in a corner — purely decorative warmth behind the
/// welcome text so the page doesn't read as an empty wash of color.
class _GlowBlob extends StatelessWidget {
  const _GlowBlob({
    required this.alignment,
    required this.diameter,
    required this.color,
  });

  final Alignment alignment;
  final double diameter;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: alignment,
      child: IgnorePointer(
        child: Container(
          width: diameter,
          height: diameter,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
  }
}
