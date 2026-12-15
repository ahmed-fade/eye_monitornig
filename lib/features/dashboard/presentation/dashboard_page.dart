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

/// Bottom-edge wave, so the photo panel blends into the page instead of
/// ending in a hard rectangle. See design.md section 4.
class _WaveClipper extends CustomClipper<Path> {
  const _WaveClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 34)
      ..quadraticBezierTo(w * 0.24, h, w * 0.5, h - 18)
      ..quadraticBezierTo(w * 0.76, h - 36, w, h - 8)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// The dashboard's hero: the project's reference eye photo as a full-bleed
/// backdrop with a wave-clipped bottom edge, a dark brand-gradient scrim for
/// legible text, the greeting, a headline, and the mode-aware start-session
/// CTA. See design.md section 4.
///
/// Asset note: `assets/images/eye_hero.png` was supplied by the project
/// owner as visual reference, not drawn for this app — swap it for a
/// properly licensed or original image before any public/commercial release.
class _PhotoHero extends StatelessWidget {
  const _PhotoHero({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final prediction = context.watch<PredictionProvider?>();
    final latest = prediction?.latestResult;
    final statusLine = latest == null
        ? "No reading yet — start a session when you're ready."
        : 'Last reading: ${_readablePrediction(latest.prediction)} · quality ${latest.qualityStatus}';

    return LayoutBuilder(
      builder: (context, c) {
        final compact = c.maxWidth < 420;
        final heroHeight = compact ? 300.0 : 340.0;
        const tileHeight = 92.0;
        const overlap = tileHeight / 2;

        return SizedBox(
          height: heroHeight + overlap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ClipPath(
                clipper: const _WaveClipper(),
                child: SizedBox(
                  height: heroHeight,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset('assets/images/eye_hero.png', fit: BoxFit.cover),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              AppColors.heroGradientStart.withValues(alpha: 0.55),
                              AppColors.heroGradientStart.withValues(alpha: 0.35),
                              AppColors.heroGradientEnd.withValues(alpha: 0.80),
                            ],
                            stops: const [0.0, 0.45, 1.0],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.lg,
                          AppSpacing.xl,
                          AppSpacing.xxxl,
                        ),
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
                                    style: AppTypography.bodyLarge(color: Colors.white.withValues(alpha: 0.9))
                                        .copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                _GlassIconButton(
                                  icon: Icons.settings_outlined,
                                  onTap: () => context.go(AppRoutes.settings),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Text(
                              'Your fatigue signal,\nread in real time.',
                              style: AppTypography.display(color: Colors.white).copyWith(height: 1.15),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              statusLine,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.body(color: Colors.white.withValues(alpha: 0.9)),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            ElevatedButton.icon(
                              onPressed: () => _goStartSession(context),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary300,
                                foregroundColor: Colors.white,
                              ),
                              icon: const Icon(Icons.arrow_forward, size: 18),
                              label: const Text('Start session'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: AppSpacing.xl,
                right: AppSpacing.xl,
                top: heroHeight - overlap,
                height: tileHeight,
                child: const _HeroStatTiles(),
              ),
            ],
          ),
        );
      },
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

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.18),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Two floating stat tiles, half-overlapping the hero photo's wave edge.
/// Quick-glance signal quality and session state; the detailed gauges live
/// in [_LatestReadingCard] below. See design.md section 8.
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
