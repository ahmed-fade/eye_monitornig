import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// A labelled horizontal gauge for a measurement (signal quality, fatigue
/// confidence, blink rate, ...). See design.md section 5: label + current
/// state on one line, a filled track below. Not for plain facts — use
/// [LabelValueRow] for those.
class MetricGauge extends StatelessWidget {
  final String label;
  final String valueLabel;
  final double value;
  final Color color;

  const MetricGauge({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              valueLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: LinearProgressIndicator(
            value: value.clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}
