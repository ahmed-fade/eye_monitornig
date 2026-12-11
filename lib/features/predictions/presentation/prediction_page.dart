import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../models/prediction.dart';
import '../../../shared/utils/formatters.dart';
import '../../../shared/widgets/error_message.dart';
import '../../../shared/widgets/loading_indicator.dart';
import '../../../shared/widgets/status_badge.dart';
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
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.screenPadding),
            children: [
              const _DisclaimerCard(),
              const SizedBox(height: AppSpacing.lg),
              _AnalyzeCard(provider: provider),
              const SizedBox(height: AppSpacing.lg),
              _EogSignalCard(values: provider.eogSignal),
              const SizedBox(height: AppSpacing.lg),
              _ServerDashboardCard(provider: provider),
              const SizedBox(height: AppSpacing.lg),
              _ServerToolsCard(provider: provider),
              const SizedBox(height: AppSpacing.lg),
              if (provider.isLoading) ...[
                const _LoadingCard(),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (provider.errorMessage != null) ...[
                ErrorMessage(
                  message: provider.errorMessage!,
                  type: _errorTypeFor(provider.errorMessage!),
                  onRetry: provider.isLoading ? null : provider.analyzeCurrentWindow,
                  retryLabel: 'Retry analysis',
                ),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: provider.clearError,
                    child: const Text('Dismiss'),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              if (provider.latestResult != null)
                _ResultCard(result: provider.latestResult!)
              else if (!provider.isLoading && provider.errorMessage == null)
                const _EmptyResultCard(),
            ],
          );
        },
      ),
    );
  }

  static ErrorType _errorTypeFor(String message) {
    final m = message.toLowerCase();
    if (m.contains('network') || m.contains('timed out') || m.contains('reach')) {
      return ErrorType.connection;
    }
    if (m.contains('authentication') || m.contains('401')) {
      return ErrorType.authentication;
    }
    if (m.contains('invalid') || m.contains('insufficient') || m.contains('need ')) {
      return ErrorType.validation;
    }
    return ErrorType.error;
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.warningText.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.science_outlined, color: AppColors.warningText),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Experimental prototype for research/educational use only. '
              'Not a medical device and not for diagnosis or treatment.',
              style: AppTypography.body(color: AppColors.warningText),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyzeCard extends StatelessWidget {
  final PredictionProvider provider;
  const _AnalyzeCard({required this.provider});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reason = provider.analyzeBlockReason;
    final canAnalyze = provider.canAnalyze;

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
            provider.isEogServerMode
                ? 'Reads the latest 10-second fatigue result calculated by the ESP32 EOG server.'
                : 'Sends the latest monitoring window to the AI backend for fatigue inference.',
            style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
          ),
          if (provider.isEogServerMode) ...[
            const SizedBox(height: AppSpacing.md),
            Text('Personal baseline', style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.xs),
            Text(
              provider.baselineRunning
                  ? 'اجلس بهدوء، عيونك مفتوحة، وارمش بشكل طبيعي.'
                  : 'شغّل baseline لمدة دقيقتين قبل أول استخدام للشخص.',
              style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (provider.baselineRunning) ...[
              LinearProgressIndicator(value: (provider.baselineCollected / provider.baselineTotal).clamp(0.0, 1.0)),
              const SizedBox(height: AppSpacing.xs),
              Text('${provider.baselineCollected.toStringAsFixed(0)} / ${provider.baselineTotal.toStringAsFixed(0)} seconds', style: AppTypography.caption(color: AppColors.secondary50)),
            ] else
              OutlinedButton.icon(
                onPressed: provider.startBaseline,
                icon: const Icon(Icons.timer_outlined),
                label: const Text('Start baseline (2 min)'),
              ),
            if (provider.baselineError != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(provider.baselineError!, style: AppTypography.caption(color: AppColors.errorText)),
            ],
          ],
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _InfoPill(
                label: 'Samples',
                value: '${provider.availableSamples}/${provider.requiredSamples}',
              ),
              _InfoPill(
                label: 'Window',
                value: provider.requiredSamples > 0
                    ? '${(provider.requiredSamples / (provider.availableSamples == 0 ? 1 : 1)).toString()} configured'
                    : 'n/a',
              ),
            ],
          ),
          if (reason != null) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              reason,
              style: AppTypography.caption(color: AppColors.warningText),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: canAnalyze ? provider.analyzeCurrentWindow : null,
              icon: provider.isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.analytics_outlined),
              label: Text(provider.isLoading ? 'Analyzing…' : 'Run analysis'),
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
            height: 180,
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
                      borderData: FlBorderData(show: true, border: Border.all(color: AppColors.grey200)),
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
          Row(
            children: [
              Expanded(child: Text('Live server data', style: AppTypography.heading3(color: theme.colorScheme.onSurface))),
              Text('updates every 5 s', style: AppTypography.caption(color: AppColors.secondary50)),
            ],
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
            Text('Last predictions', style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface).copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: AppSpacing.sm),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 34,
                dataRowMinHeight: 34,
                dataRowMaxHeight: 40,
                columns: const [
                  DataColumn(label: Text('Window')),
                  DataColumn(label: Text('Result')),
                  DataColumn(label: Text('RMS')),
                  DataColumn(label: Text('Blinks/min')),
                  DataColumn(label: Text('Gain')),
                ],
                rows: history.take(10).map((row) {
                  final features = row['features'] is Map ? row['features'] as Map : const <dynamic, dynamic>{};
                  String n(dynamic value, [int decimals = 3]) => value is num ? value.toDouble().toStringAsFixed(decimals) : '--';
                  return DataRow(cells: [
                    DataCell(Text('${n(row['window_start_s'], 0)}–${n(row['window_end_s'], 0)}')),
                    DataCell(Text(row['predicted_class']?.toString() ?? '--')),
                    DataCell(Text(n(features['RMS']))),
                    DataCell(Text(n(features['Blink_Rate_bpm'], 0))),
                    DataCell(Text(n(row['gain'], 0))),
                  ]);
                }).toList(growable: false),
              ),
            ),
          ],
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: AppColors.grey50, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: AppTypography.caption(color: AppColors.secondary50)),
        const SizedBox(height: 2),
        Text(value, style: AppTypography.bodyLarge(color: Theme.of(context).colorScheme.onSurface).copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class _ServerToolsCard extends StatelessWidget {
  final PredictionProvider provider;
  const _ServerToolsCard({required this.provider});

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
        Text('اجلس بهدوء 60 ثانية لمعايرة gain.', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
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
        Text('سجّل Rested أو Tired لاستخدامه لاحقاً في التدريب.', style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: AppSpacing.sm),
        if (provider.recording)
          Row(children: [
            Expanded(child: Text('REC ${provider.recordingLabel?.toUpperCase() ?? ''} · ${provider.recordingSeconds.toStringAsFixed(0)} s', style: AppTypography.body(color: AppColors.errorText).copyWith(fontWeight: FontWeight.w700))),
            ElevatedButton.icon(onPressed: provider.stopRecording, icon: const Icon(Icons.stop), label: const Text('Stop')),
          ])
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
          Row(
            children: [
              Expanded(
                child: Text(
                  'Prediction result',
                  style: AppTypography.heading3(color: theme.colorScheme.onSurface),
                ),
              ),
              StatusBadge(label: statusLabel, type: statusType),
            ],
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
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTypography.body(color: theme.colorScheme.onSurface)
                  .copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyResultCard extends StatelessWidget {
  const _EmptyResultCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        children: [
          const Icon(Icons.insights_outlined, size: 40, color: AppColors.secondary50),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'No prediction yet',
            style: AppTypography.bodyLarge(color: Theme.of(context).colorScheme.onSurface)
                .copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Start the ESP32 and wait for the server to produce a complete 10-second result.',
            textAlign: TextAlign.center,
            style: AppTypography.body(color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  final String label;
  final String value;
  const _InfoPill({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.grey50,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.grey200),
      ),
      child: Text(
        '$label: $value',
        style: AppTypography.caption(color: AppColors.grey800)
            .copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
