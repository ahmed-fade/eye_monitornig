import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/app_logo.dart';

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

  @override
  void initState() {
    super.initState();
    _fade.forward();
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
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 600), () {
          if (mounted) _finish();
        }),
      );
    }

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [AppColors.primary0, theme.colorScheme.surface],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _fade,
              child: Hero(
                tag: 'app-logo',
                child: reduceMotion
                    ? const AppLogo.mark(size: 140)
                    : AppLogo.mark(
                        size: 140,
                        animate: true,
                        duration: const Duration(milliseconds: 3600),
                        onComplete: _finish,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
