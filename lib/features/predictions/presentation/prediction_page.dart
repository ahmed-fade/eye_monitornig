import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../models/prediction.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/adaptive_header_row.dart';
import '../../../shared/widgets/app_alert.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/label_value_row.dart';
import 'prediction_provider.dart';

class PredictionPage extends StatelessWidget {
  const PredictionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppConfig.eogServerBaseUrl.isNotEmpty ? 'EOG Server Dashboard' : 'Fatigue Results'),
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
                if (provider.isEogServerMode) ...[
                  // One action: claim the device, record a fresh baseline,
                  // then show live results until the user stops. Starting a
                  // session always takes the device over from whoever had it
                  // — there is no separate "take over" banner/flow anymore.
                  _SessionControlCard(provider: provider),
                  const SizedBox(height: AppSpacing.lg),
                  if (provider.isWearingSession) ...[
                    if (provider.isLoading) ...[
                      const _LoadingCard(),
                      const SizedBox(height: AppSpacing.lg),
                    ],
                    if (provider.latestResult != null)
                      _ResultCard(result: provider.latestResult!)
                    else if (!provider.isLoading && provider.errorMessage == null)
                      const _EmptyResultCard(),
                    const SizedBox(height: AppSpacing.lg),
                    _EogSignalCard(values: provider.eogSignal),
                    const SizedBox(height: AppSpacing.lg),
                    _ServerDashboardCard(provider: provider),
                  ],
                ] else ...[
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

/// The one action that puts the glasses "in use": claims the device as this
/// signed-in user (taking it over from anyone else, "last claim wins"),
/// records a fresh personal baseline, then starts live polling until the
/// user taps Stop. Replaces the old separate Baseline button + silent
/// background polling + a persistent "device in use by another account"
/// banner that kept nagging a user who was no longer even looking at results.
class _SessionControlCard extends StatelessWidget {
  final PredictionProvider provider;
  const _SessionControlCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wearing = provider.isWearingSession;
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
            wearing ? 'Wearing session active' : 'Put the glasses on',
            style: AppTypography.heading3(color: theme.colorScheme.onSurface),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            wearing
                ? 'Recording your personal baseline, then live fatigue results until you stop.'
                : 'Starts with a 2-minute personal baseline, then shows live results from the EOG server until you stop. Starting a session always takes the glasses over, even if someone else was using them.',
            style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (wearing && provider.baselineRunning) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Recording baseline — sit still, keep your eyes open, blink normally.',
              style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.sm),
            LinearProgressIndicator(value: (provider.baselineCollected / provider.baselineTotal).clamp(0.0, 1.0)),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${provider.baselineCollected.toStringAsFixed(0)} / ${provider.baselineTotal.toStringAsFixed(0)} seconds',
              style: AppTypography.caption(color: AppColors.secondary50),
            ),
          ],
          if (provider.baselineError != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(provider.baselineError!, style: AppTypography.caption(color: AppColors.errorText)),
          ],
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: wearing
                ? OutlinedButton.icon(
                    onPressed: provider.stopWearingSession,
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Stop session'),
                  )
                : ElevatedButton.icon(
                    onPressed: provider.startWearingSession,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Start wearing session'),
                  ),
          ),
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

class _EogSignalCard extends StatelessWidget {
  final List<double> values;
  const _EogSignalCard({required this.values});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          Text('Live EOG signal', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            values.length < 2 ? 'Waiting for samples from ESP32…' : 'Latest samples from the cloud server',
            style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            height: (MediaQuery.sizeOf(context).height * 0.24).clamp(160.0, 280.0),
            child: values.length < 2
                ? Center(child: Text('No waveform yet', style: AppTypography.body(color: AppColors.secondary50)))
                : LineChart(
                    LineChartData(
                      minY: 0,
                      maxY: 1,
                      minX: 0,
                      maxX: (values.length - 1).toDouble(),
                      titlesData: const FlTitlesData(
                        topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                        bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      ),
                      gridData: const FlGridData(show: false),
                      borderData: FlBorderData(show: true, border: Border.all(color: Theme.of(context).colorScheme.outline)),
                      lineTouchData: const LineTouchData(enabled: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
                          isCurved: true,
                          color: AppColors.primary300,
                          barWidth: 2,
                          dotData: const FlDotData(show: false),
                          belowBarData: BarAreaData(show: true, color: AppColors.primary300.withValues(alpha: 0.08)),
                        ),
                      ],
                    ),
                    duration: Duration.zero,
                  ),
          ),
        ],
      ),
    );
  }
}

class _ServerDashboardCard extends StatelessWidget {
  final PredictionProvider provider;
  const _ServerDashboardCard({required this.provider});

  String _feature(String key, {int decimals = 3}) {
    final value = provider.latestResult?.features[key];
    if (value is num) return value.toDouble().toStringAsFixed(decimals);
    return '--';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = provider.latestResult;
    final history = provider.serverHistory.reversed.toList(growable: false);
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
            title: Text('Live server data', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
            trailing: Text('updates every 5 s', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _ServerMetric(label: 'RMS (mV)', value: _feature('RMS')),
              _ServerMetric(label: 'Blinks / min', value: _feature('Blink_Rate_bpm', decimals: 0)),
              _ServerMetric(label: 'ADC range (mV)', value: provider.adcMin == null ? '--' : '${provider.adcMin!.toStringAsFixed(0)} – ${provider.adcMax!.toStringAsFixed(0)}'),
              _ServerMetric(label: 'Gain', value: provider.serverGain?.toStringAsFixed(0) ?? '--'),
              _ServerMetric(label: 'Gaps', value: '${provider.serverGaps}'),
            ],
          ),
          if (result != null && result.message.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(result.message, style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant)),
          ],
          if (history.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Recent checks', style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            Text('The latest results from the EOG server, newest first.', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
            const SizedBox(height: AppSpacing.sm),
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: theme.colorScheme.outline),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < history.length && i < 6; i++)
                    _RecentCheckRow(
                      row: history[i],
                      isLast: i == history.length - 1 || i == 5,
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecentCheckRow extends StatelessWidget {
  const _RecentCheckRow({required this.row, required this.isLast});

  final Map<String, dynamic> row;
  final bool isLast;

  static String _labelFor(String prediction) {
    final p = prediction.toLowerCase().replaceAll('_', ' ');
    if (p.contains('baseline')) return 'Baseline needed';
    if (p.contains('fatigue') || p.contains('tired') || p.contains('drowsy')) return 'Fatigue detected';
    if (p.contains('no ') || p.contains('alert') || p.contains('normal')) return 'No fatigue';
    if (p.contains('bad') || p.contains('signal')) return 'Signal problem';
    return prediction.replaceAll('_', ' ');
  }

  static (StatusType, Color) _styleFor(String prediction) {
    final p = prediction.toLowerCase().replaceAll('_', ' ');
    if (p.contains('baseline')) return (StatusType.warning, AppColors.warningText);
    if (p.contains('fatigue') || p.contains('tired') || p.contains('drowsy')) {
      return (StatusType.error, AppColors.errorText);
    }
    if (p.contains('no ') || p.contains('alert') || p.contains('normal')) {
      return (StatusType.success, AppColors.successText);
    }
    if (p.contains('bad') || p.contains('signal')) {
      return (StatusType.warning, AppColors.warningText);
    }
    return (StatusType.neutral, AppColors.secondary50);
  }

  DateTime? get _time {
    final receivedAt = row['received_at'];
    if (receivedAt is num) {
      return DateTime.fromMillisecondsSinceEpoch((receivedAt * 1000).round());
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prediction = row['predicted_class']?.toString() ?? row['status']?.toString() ?? 'unknown';
    final (_, dotColor) = _styleFor(prediction);
    final time = _time;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
      decoration: isLast
          ? null
          : BoxDecoration(
              border: Border(bottom: BorderSide(color: theme.colorScheme.outline)),
            ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              _labelFor(prediction),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.body(color: theme.colorScheme.onSurface)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (time != null)
            Text(
              AppFormatters.formatTime(time),
              style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

class _ServerMetric extends StatelessWidget {
  final String label;
  final String value;
  const _ServerMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 2),
        Text(value, style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// Gain calibration and RESTED/TIRED training-data capture. Not part of the
/// everyday "wear the glasses, see results" flow, so this card lives on the
/// Settings "Research tools" screen (settings_page.dart), not on the results
/// page where a normal user would otherwise see training controls that have
/// no effect on their own live results.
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
        const Divider(height: 28),
        Text('Record training data', style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpacing.xs),
        Text('Record RESTED or TIRED samples to use later for training.', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.sm),
        if (provider.recording)
          LayoutBuilder(builder: (context, constraints) {
            final rec = Text('REC ${provider.recordingLabel?.toUpperCase() ?? ''} · ${provider.recordingSeconds.toStringAsFixed(0)} s', style: AppTypography.body(color: AppColors.errorText).copyWith(fontWeight: FontWeight.w700));
            final stop = ElevatedButton.icon(onPressed: provider.stopRecording, icon: const Icon(Icons.stop), label: const Text('Stop'));
            if (constraints.maxWidth < 360) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [rec, const SizedBox(height: AppSpacing.sm), SizedBox(width: double.infinity, child: stop)]);
            }
            return Row(children: [Expanded(child: rec), const SizedBox(width: AppSpacing.sm), stop]);
          })
        else
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            ElevatedButton.icon(onPressed: () => provider.startRecording('rest'), icon: const Icon(Icons.self_improvement), label: const Text('Record RESTED')),
            ElevatedButton.icon(onPressed: () => provider.startRecording('tired'), icon: const Icon(Icons.battery_alert), label: const Text('Record TIRED')),
          ]),
        if (provider.recordingGaps > 0) Text('Gaps: ${provider.recordingGaps}', style: AppTypography.caption(color: AppColors.warningText)),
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
    final p = result.prediction.toLowerCase();
    if (p.contains('fatigue') || p.contains('drowsy') || p.contains('tired')) {
      return (StatusType.error, 'Fatigue indicated');
    }
    if (p.contains('alert') || p.contains('normal') || p.contains('awake')) {
      return (StatusType.success, 'Alert');
    }
    return (StatusType.neutral, 'Result');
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

