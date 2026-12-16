import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/config/app_config.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/scroll_reveal.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/metric_gauge.dart';
import '../../../shared/utils/responsive_layout.dart';
import '../../device/presentation/ble_provider.dart';
import '../../authentication/presentation/auth_provider.dart';
import '../../predictions/presentation/prediction_provider.dart';

/// True when the glasses push straight to the EOG server over WiFi. In this
/// mode there is no Device/Monitoring tab — the whole session lives on the
/// Results (server dashboard) page. See design.md section 0.
bool get _isServerMode => AppConfig.eogServerBaseUrl.isNotEmpty;

/// Mode-aware target for "start a session": the BLE Monitoring page is not
/// reachable from server mode's nav bar, so it must never be the target
/// there. See design.md section 0.
void _goStartSession(BuildContext context) => context.go(
      _isServerMode ? AppRoutes.serverDashboard : AppRoutes.monitoring,
    );

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final displayName = user?.displayName?.trim().isNotEmpty == true
        ? user!.displayName!.trim()
        : user?.email.split('@').first ?? 'there';

    return Scaffold(
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.maxPageWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RevealOnScroll(index: 0, child: _PhotoHero(displayName: displayName)),
                  const SizedBox(height: AppSpacing.xl),
                  RevealOnScroll(
                    index: 1,
                    child: Padding(
                      padding: context.pagePadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () => _goStartSession(context),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary300,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.arrow_forward, size: 18),
                              label: const Text('Start session'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          const _HeroStatTiles(),
                          const SizedBox(height: AppSpacing.xxl),
                          Text('Today', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
                          const SizedBox(height: AppSpacing.md),
                          const _LatestReadingCard(),
                          const SizedBox(height: AppSpacing.md),
                          const _LiveStatusCard(),
                          if (!_isServerMode) const _DeviceStatusCard(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  RevealOnScroll(
                    index: 2,
                    child: Padding(
                      padding: context.pagePadding,
                      child: Text('Shortcuts', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  RevealOnScroll(index: 2, child: const _ShortcutsRail()),
                  const SizedBox(height: AppSpacing.xxl),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The dashboard's hero: the project's reference eye photo shown in full
/// (no crop, no scrim, no blur) so its own baked-in "Blink Rate" / "Eye
/// Moisture" callouts stay fully legible, with the greeting above it and
/// the headline/status line below it — text never sits on top of the image.
/// The start-session CTA and stat tiles live further below, outside this
/// widget — see [DashboardPage.build]. See design.md section 4.
///
/// Asset note: `assets/images/eye_hero.png` was supplied by the project
/// owner as visual reference, not drawn for this app — swap it for a
/// properly licensed or original image before any public/commercial release.
class _PhotoHero extends StatelessWidget {
  const _PhotoHero({required this.displayName});

  final String displayName;

  /// The asset's own pixel size, so `AspectRatio` shows every pixel of it
  /// via `BoxFit.contain` with no crop and no letterboxing.
  static const double _imageAspectRatio = 860 / 415;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prediction = context.watch<PredictionProvider?>();
    final latest = prediction?.latestResult;
    final statusLine = latest == null
        ? "No reading yet — start a session when you're ready."
        : 'Last reading: ${_readablePrediction(latest.prediction)} · quality ${latest.qualityStatus}';

    return Padding(
      padding: context.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hello, $displayName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyLarge(color: theme.colorScheme.onSurfaceVariant)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              _IconCircleButton(
                icon: Icons.settings_outlined,
                onTap: () => context.go(AppRoutes.settings),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.hero),
            child: ColoredBox(
              color: AppColors.secondary0,
              child: AspectRatio(
                aspectRatio: _imageAspectRatio,
                child: Image.asset('assets/images/eye_hero.png', fit: BoxFit.contain),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: AppColors.primary0,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, size: 14, color: AppColors.primary300),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'LIVE SIGNAL',
                  style: AppTypography.caption(color: AppColors.primary300)
                      .copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text.rich(
            TextSpan(
              style: AppTypography.heroTagline(color: theme.colorScheme.onSurface),
              children: [
                const TextSpan(text: 'Your fatigue signal,\n'),
                TextSpan(
                  text: 'read in real time.',
                  style: const TextStyle(color: AppColors.primary300),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            statusLine,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  static String _readablePrediction(String prediction) {
    switch (prediction) {
      case 'insufficient_evidence':
        return 'needs a clearer signal';
      case 'unknown':
        return 'not yet analysed';
      default:
        return prediction.replaceAll('_', ' ');
    }
  }
}

class _IconCircleButton extends StatelessWidget {
  const _IconCircleButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: theme.colorScheme.onSurface, size: 20),
        ),
      ),
    );
  }
}

/// Two stat tiles below the hero's "Start session" button, for a quick-glance
/// read of signal quality and session state; the detailed gauges live in
/// [_LatestReadingCard] below. See design.md section 8.
class _HeroStatTiles extends StatelessWidget {
  const _HeroStatTiles();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PredictionProvider?>();
    final latest = provider?.latestResult;

    final quality = latest?.qualityStatus;
    final qualityColor = quality == 'good'
        ? AppColors.successText
        : (quality == 'poor' ? AppColors.errorText : AppColors.grey400);

    final String sessionLabel;
    final IconData sessionIcon;
    if (provider?.recording ?? false) {
      sessionLabel = 'Recording';
      sessionIcon = Icons.fiber_manual_record;
    } else if ((provider?.baselineRunning ?? false) || (provider?.calibrationRunning ?? false)) {
      sessionLabel = 'Calibrating';
      sessionIcon = Icons.tune;
    } else if (latest != null) {
      sessionLabel = '${(latest.confidence * 100).round()}% conf.';
      sessionIcon = Icons.insights_outlined;
    } else {
      sessionLabel = 'Ready';
      sessionIcon = Icons.radio_button_unchecked;
    }

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.graphic_eq,
            iconColor: qualityColor,
            label: 'Signal',
            value: quality == null ? '—' : quality[0].toUpperCase() + quality.substring(1),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: _StatTile(
            icon: sessionIcon,
            iconColor: AppColors.primary300,
            label: 'Session',
            value: sessionLabel,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.soft,
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: AppTypography.caption(color: theme.colorScheme.onSurfaceVariant)),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Signal quality and fatigue-confidence gauges from the latest prediction.
/// Only rendered once a reading actually exists.
class _LatestReadingCard extends StatelessWidget {
  const _LatestReadingCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PredictionProvider?>();
    final latest = provider?.latestResult;
    if (latest == null) return const SizedBox.shrink();

    final quality = latest.qualityStatus.toLowerCase();
    final qualityValue = quality == 'good' ? 1.0 : (quality == 'poor' ? 0.25 : 0.6);
    final qualityColor = quality == 'good'
        ? AppColors.successText
        : (quality == 'poor' ? AppColors.errorText : AppColors.warningText);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Latest reading',
            style: AppTypography.bodyLarge(color: theme.colorScheme.onSurface)
                .copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: AppSpacing.lg),
          MetricGauge(
            label: 'Signal quality',
            valueLabel: latest.qualityStatus,
            value: qualityValue,
            color: qualityColor,
          ),
          if (latest.confidence > 0) ...[
            const SizedBox(height: AppSpacing.lg),
            MetricGauge(
              label: 'Confidence',
              valueLabel: '${(latest.confidence * 100).round()}%',
              value: latest.confidence,
              color: AppColors.primary300,
            ),
          ],
        ],
      ),
    );
  }
}

/// Shown on the home page while the EOG server is recording or calibrating,
/// so the user always sees the hardware state without opening other screens.
class _LiveStatusCard extends StatelessWidget {
  const _LiveStatusCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<PredictionProvider?>();
    if (provider == null) return const SizedBox.shrink();

    final recording = provider.recording;
    final baseline = provider.baselineRunning;
    final calibration = provider.calibrationRunning;
    if (!recording && !baseline && !calibration) {
      return const SizedBox.shrink();
    }

    final String title;
    final String subtitle;
    final IconData icon;
    final Color accent;
    final Color tint;
    final double? progress;

    if (recording) {
      title = 'Recording ${(provider.recordingLabel ?? 'data').toUpperCase()}';
      subtitle = '${provider.recordingSeconds.toStringAsFixed(0)} s recorded';
      icon = Icons.fiber_manual_record;
      accent = AppColors.errorText;
      tint = AppColors.errorBg;
      progress = null;
    } else if (baseline) {
      title = 'Baseline in progress';
      subtitle =
          '${provider.baselineCollected.toStringAsFixed(0)} / ${provider.baselineTotal.toStringAsFixed(0)} seconds';
      icon = Icons.timer_outlined;
      accent = AppColors.primary300;
      tint = AppColors.primary0;
      progress = provider.baselineTotal <= 0
          ? null
          : (provider.baselineCollected / provider.baselineTotal).clamp(0.0, 1.0);
    } else {
      title = 'Calibration in progress';
      subtitle =
          '${provider.calibrationCollected.toStringAsFixed(0)} / ${provider.calibrationTotal.toStringAsFixed(0)} seconds';
      icon = Icons.tune;
      accent = AppColors.infoText;
      tint = AppColors.infoBg;
      progress = provider.calibrationTotal <= 0
          ? null
          : (provider.calibrationCollected / provider.calibrationTotal)
              .clamp(0.0, 1.0);
    }

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge(
                        color: theme.colorScheme.onSurface,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      style: AppTypography.body(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                backgroundColor: theme.colorScheme.surfaceContainerLow,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          if (recording)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: provider.stopRecording,
                icon: const Icon(Icons.stop, size: 20),
                label: const Text('Stop recording'),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () => context.go(AppRoutes.predictions),
                icon: const Icon(Icons.insights_outlined, size: 20),
                label: const Text('Open results'),
              ),
            ),
        ],
      ),
    );
  }
}

class _DeviceStatusCard extends StatelessWidget {
  const _DeviceStatusCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ble = context.watch<BleProvider?>();
    final connected = ble?.isConnected ?? false;
    final name = ble?.connectedDevice?.displayName;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: connected ? AppColors.primary0 : theme.colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
                child: Icon(
                  connected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                  color: connected ? AppColors.primary300 : theme.colorScheme.onSurfaceVariant,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      connected ? 'Device connected' : 'Device not connected',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyLarge(
                        color: theme.colorScheme.onSurface,
                      ).copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      connected
                          ? 'Connected to ${name ?? 'your EOG device'}.'
                          : 'Connect your EOG glasses to begin monitoring.',
                      style: AppTypography.body(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => context.go(AppRoutes.device),
              icon: Icon(connected ? Icons.bluetooth : Icons.bluetooth_searching, size: 20),
              label: Text(connected ? 'Manage device' : 'Connect device'),
            ),
          ),
        ],
      ),
    );
  }
}

/// A horizontal rail of icon shortcuts, replacing the old boxed-card grid —
/// a lighter, more distinct pattern for frequent single-tap navigation.
/// See design.md section 8.
class _ShortcutsRail extends StatelessWidget {
  const _ShortcutsRail();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: context.pagePadding.left),
        children: [
          _ShortcutButton(
            icon: Icons.monitor_heart_outlined,
            label: 'Session',
            onTap: () => _goStartSession(context),
          ),
          const SizedBox(width: AppSpacing.lg),
          _ShortcutButton(
            icon: Icons.insights_outlined,
            label: 'Results',
            onTap: () => context.go(AppRoutes.predictions),
          ),
          const SizedBox(width: AppSpacing.lg),
          _ShortcutButton(
            icon: Icons.history_outlined,
            label: 'History',
            onTap: () => context.go(AppRoutes.history),
          ),
          const SizedBox(width: AppSpacing.lg),
          _ShortcutButton(
            icon: Icons.settings_outlined,
            label: 'Settings',
            onTap: () => context.go(AppRoutes.settings),
          ),
          if (!_isServerMode) ...[
            const SizedBox(width: AppSpacing.lg),
            _ShortcutButton(
              icon: Icons.bluetooth_outlined,
              label: 'Device',
              onTap: () => context.go(AppRoutes.device),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShortcutButton extends StatelessWidget {
  const _ShortcutButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 72,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          hoverColor: AppColors.primary0,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.primary0,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary300, size: 24),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption(color: theme.colorScheme.onSurface)
                    .copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
