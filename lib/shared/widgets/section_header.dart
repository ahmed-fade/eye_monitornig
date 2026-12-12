import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;

  const SectionHeader({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.heading3(color: theme.colorScheme.onSurface),
          ),
        ),
        if (action != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Flexible(flex: 0, child: action!),
        ],
      ],
    );
  }
}
