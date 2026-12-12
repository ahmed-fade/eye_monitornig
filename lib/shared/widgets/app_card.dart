import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final bool showShadow;
  final Color? color;

  const AppCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.showShadow = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppRadius.card);
    final decoration = BoxDecoration(
      color: color ?? theme.colorScheme.surface,
      borderRadius: radius,
      border: Border.all(color: theme.colorScheme.outline),
      boxShadow: showShadow ? AppShadows.soft : null,
    );
    final content = Padding(
      padding: padding ?? const EdgeInsets.all(AppSpacing.lg),
      child: child,
    );

    if (onTap == null) {
      return Container(decoration: decoration, child: content);
    }

    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: decoration,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          hoverColor: theme.colorScheme.primary.withValues(alpha: 0.04),
          splashColor: theme.colorScheme.primary.withValues(alpha: 0.08),
          child: content,
        ),
      ),
    );
  }
}
