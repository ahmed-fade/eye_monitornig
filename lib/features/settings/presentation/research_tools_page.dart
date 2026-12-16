import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_theme.dart';
import '../../predictions/presentation/prediction_page.dart' show ServerToolsCard;
import '../../predictions/presentation/prediction_provider.dart';

/// Gain calibration and RESTED/TIRED training-data capture, moved off the
/// everyday results screen. These controls don't affect what a normal user
/// sees in "Start wearing session" — they exist to calibrate the amplifier
/// once, and to collect labeled recordings for future offline model
/// training. A regular user has no reason to open this screen.
class ResearchToolsPage extends StatelessWidget {
  const ResearchToolsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PredictionProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Research tools')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                'For calibrating the device. Not needed for everyday monitoring. Rested and tired recordings are on the Server tab.',
                style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.lg),
              ServerToolsCard(provider: provider),
            ],
          ),
        ),
      ),
    );
  }
}
