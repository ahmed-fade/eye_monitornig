import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

/// Renders [title] and [trailing] side-by-side when the title has at least
/// [minTitleWidth] logical pixels. Otherwise stacks trailing below the title.
class AdaptiveHeaderRow extends StatelessWidget {
  final Widget title;
  final Widget trailing;
  final double minTitleWidth;
  final CrossAxisAlignment crossAxisAlignment;

  const AdaptiveHeaderRow({
    super.key,
    required this.title,
    required this.trailing,
    this.minTitleWidth = 140,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Heuristic: if the row is very narrow, stack.
        final canInline = constraints.maxWidth.isFinite &&
            constraints.maxWidth >= (minTitleWidth + 120);
        if (!canInline) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              const SizedBox(height: AppSpacing.sm),
              trailing,
            ],
          );
        }
        return Row(
          crossAxisAlignment: crossAxisAlignment,
          children: [
            Expanded(child: title),
            const SizedBox(width: AppSpacing.md),
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.45),
                child: Align(alignment: Alignment.centerRight, child: trailing),
              ),
            ),
          ],
        );
      },
    );
  }
}
