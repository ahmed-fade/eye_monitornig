import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Label/value pair that stacks when narrow to avoid one-character wrapping.
class LabelValueRow extends StatelessWidget {
  final String label;
  final String value;
  final double minValueWidth;

  const LabelValueRow({
    super.key,
    required this.label,
    required this.value,
    this.minValueWidth = 120,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = AppTypography.body(color: theme.colorScheme.onSurfaceVariant);
    final valueStyle = AppTypography.body(color: theme.colorScheme.onSurface)
        .copyWith(fontWeight: FontWeight.w600);

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth.isFinite &&
            constraints.maxWidth < (160 + minValueWidth);
        if (stacked) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: labelStyle),
                const SizedBox(height: 2),
                Text(value, style: valueStyle),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Text(label, style: labelStyle),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 3,
                child: Text(
                  value,
                  style: valueStyle,
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
