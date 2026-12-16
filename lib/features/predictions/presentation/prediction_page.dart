import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../models/prediction.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/status_badge.dart';
import '../domain/fatigue_label.dart';
import 'server/server_home.dart';
import '../../../shared/widgets/adaptive_header_row.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/label_value_row.dart';
import 'prediction_provider.dart';

class PredictionPage extends StatelessWidget {
  const PredictionPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (AppConfig.eogServerBaseUrl.isNotEmpty) return const ServerHome();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Fatigue Results'),
        actions: [
          Consumer<PredictionProvider>(
            builder: (context, provider, _) {
              if (provider.latestResult == null && provider.errorMessage == null) {
                return const SizedBox.shrink();
              }
              return IconButton(
                tooltip: 'Clear result',
                onPressed: provider.clearResult,
                icon: const Icon(Icons.clear_all),
              );
            },
          ),
        ],
      ),
      body: Consumer<PredictionProvider>(
        builder: (context, provider, _) {
          return _ErrorAlertHost(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                ...[
                  _AnalyzeCard(provider: provider),
                  const SizedBox(height: AppSpacing.lg),
                  if (provider.isLoading) ...[
                    const _LoadingCard(),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (provider.latestResult != null)
                    _ResultCard(result: provider.latestResult!)
                  else if (!provider.isLoading && provider.errorMessage == null)
                    const _EmptyResultCard(),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Shows provider errors as SweetAlert-style dialogs instead of inline text.
class _ErrorAlertHost extends StatefulWidget {
  const _ErrorAlertHost({required this.child});

  final Widget child;

  @override
  State<_ErrorAlertHost> createState() => _ErrorAlertHostState();
}

class _ErrorAlertHostState extends State<_ErrorAlertHost> {
  String? _shownMessage;

  String _titleFor(String message) {
    final m = message.toLowerCase();
    if (m.contains('connection') || m.contains('timed out') || m.contains('reach') || m.contains('unavailable')) {
      return 'Connection problem';
    }
    if (m.contains('sign in') || m.contains('session') || m.contains('authentication')) {
      return 'Sign-in required';
    }
    if (m.contains('sample') || m.contains('signal') || m.contains('window')) {
      return 'Not enough signal';
    }
    if (m.contains('server')) {
      return 'Server problem';
    }
    return 'Something went wrong';
  }

  Future<void> _show(String message) async {
    if (!mounted) return;
    final provider = context.read<PredictionProvider>();
    await AppAlert.error(
      context,
      title: _titleFor(message),
      message: message,
      confirmText: 'Try again',
      cancelText: 'Dismiss',
      onConfirm: provider.analyzeCurrentWindow,
      onDismiss: provider.clearError,
    );
    if (mounted) setState(() => _shownMessage = null);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PredictionProvider>();
    final message = provider.errorMessage;
    if (message != null && message != _shownMessage) {
      _shownMessage = message;
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(message));
    } else if (message == null) {
      _shownMessage = null;
    }
    return widget.child;
  }
}

class _AnalyzeCard extends StatelessWidget {
  final PredictionProvider provider;
  const _AnalyzeCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason = provider.analyzeBlockReason;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: theme.colorScheme.outline),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Analyze current signal window',
            style: AppTypography.heading3(color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Sends the latest monitoring window to the AI backend for fatigue inference.',
            style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (reason != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              reason,
              style: AppTypography.caption(color: AppColors.warningText),
            ),
          ],
        ],
      ),
    );
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: const LoadingIndicator(message: 'Requesting prediction from AI service…'),
    );
  }
}

/// Gain calibration, shown on the Settings "Research tools" screen. Rested and
/// tired recordings live on the Server tab, where they are locked until the
/// signal is good.
class ServerToolsCard extends StatelessWidget {
  final PredictionProvider provider;
  const ServerToolsCard({super.key, required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calibration = provider.calibrationResult;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Server controls', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
        const SizedBox(height: AppSpacing.md),
        Text('Calibration', style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpacing.xs),
        Text('Sit still for 60 seconds to calibrate the gain.', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.sm),
        if (provider.calibrationRunning) ...[
          LinearProgressIndicator(value: (provider.calibrationCollected / provider.calibrationTotal).clamp(0.0, 1.0)),
          const SizedBox(height: AppSpacing.xs),
          Text('${provider.calibrationCollected.toStringAsFixed(0)} / ${provider.calibrationTotal.toStringAsFixed(0)} seconds', style: AppTypography.caption(color: AppColors.secondary50)),
        ] else
          OutlinedButton.icon(onPressed: provider.startCalibration, icon: const Icon(Icons.tune), label: const Text('Start calibration (60 s)')),
        if (calibration != null && !provider.calibrationRunning)
          Text('Rest RMS: ${calibration['rest_rms_adc_mv'] ?? '--'} mV · Suggested gain: ${calibration['suggested_gain'] ?? '--'}', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final PredictionResult result;
  const _ResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (statusType, statusLabel) = _statusFor(result);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: theme.colorScheme.outline),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AdaptiveHeaderRow(
            title: Text(
              'Prediction result',
              style: AppTypography.heading3(color: theme.colorScheme.onSurface),
            ),
            trailing: StatusBadge(label: statusLabel, type: statusType),
          ),
          const SizedBox(height: AppSpacing.md),
          _ResultRow(label: 'Prediction', value: _prettyPrediction(result.prediction)),
          _ResultRow(
            label: 'Timestamp',
            value: AppFormatters.formatDateTime(result.windowStart),
          ),
          _ResultRow(label: 'Window', value: '${result.windowDurationSeconds.toStringAsFixed(1)} s'),
          _ResultRow(label: 'Model version', value: result.modelVersion),
          _ResultRow(label: 'Signal quality', value: result.qualityStatus),
          if (result.message.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              result.message,
              style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
          if (result.probabilities.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Probabilities',
              style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            ...result.probabilities.entries.map(
              (e) => _ResultRow(
                label: e.key,
                value: '${(e.value * 100).toStringAsFixed(1)}%',
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Text(
            'Generated: ${AppFormatters.formatDateTime(result.createdAt)}',
            style: AppTypography.caption(color: AppColors.secondary50),
          ),
        ],
      ),
    );
  }

  static (StatusType, String) _statusFor(PredictionResult result) {
    if (result.isInsufficient) return (StatusType.warning, 'Insufficient evidence');
    return switch (fatigueStateOf(result.prediction)) {
      FatigueState.fatigued => (StatusType.error, 'Fatigue indicated'),
      FatigueState.rested => (StatusType.success, 'Alert'),
      _ => (StatusType.neutral, 'Result'),
    };
  }

  static String _prettyPrediction(String p) => p.replaceAll('_', ' ');
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;
  const _ResultRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return LabelValueRow(label: label, value: value);
  }
}

class _EmptyResultCard extends StatelessWidget {
  const _EmptyResultCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      showShadow: false,
      color: theme.colorScheme.surfaceContainerLow,
      child: Column(
        children: [
          Icon(Icons.insights_outlined, size: 40, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No prediction yet',
            style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                .copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Start the ESP32 and wait for the server to produce a complete 10-second result.',
            textAlign: TextAlign.center,
            style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

