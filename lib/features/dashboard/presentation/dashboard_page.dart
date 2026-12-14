import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/scroll_reveal.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/utils/responsive_layout.dart';
import '../../device/presentation/ble_provider.dart';
import '../../authentication/presentation/auth_provider.dart';
import '../../predictions/presentation/prediction_provider.dart';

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1000;
            final overview = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RevealOnScroll(
                  index: 1,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Overview', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
                      const SizedBox(height: AppSpacing.md),
                      const _LiveStatusCard(),
                      _DeviceStatusCard(),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                RevealOnScroll(
                  index: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Quick actions', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
                      const SizedBox(height: AppSpacing.md),
                      LayoutBuilder(
                        builder: (context, c) {
                          final cols = c.maxWidth < 340 ? 1 : (c.maxWidth >= 900 ? 4 : 2);
                          final totalSpacing = AppSpacing.md * (cols - 1);
                          final cardWidth = (c.maxWidth - totalSpacing) / cols;
                          return Wrap(
                            spacing: AppSpacing.md,
                            runSpacing: AppSpacing.md,
                            children: [
                              _QuickActionCard(width: cardWidth, icon: Icons.monitor_heart_outlined, title: 'Start session', subtitle: 'Begin live monitoring', onTap: () => context.go(AppRoutes.monitoring)),
                              _QuickActionCard(width: cardWidth, icon: Icons.insights_outlined, title: 'Results', subtitle: 'View fatigue estimates', onTap: () => context.go(AppRoutes.predictions)),
                              _QuickActionCard(width: cardWidth, icon: Icons.history_outlined, title: 'History', subtitle: 'Review past sessions', onTap: () => context.go(AppRoutes.history)),
                              _QuickActionCard(width: cardWidth, icon: Icons.settings_outlined, title: 'Settings', subtitle: 'Manage your account', onTap: () => context.go(AppRoutes.settings)),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ],
            );
            final profile = RevealOnScroll(
              index: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your profile', style: AppTypography.heading3(color: theme.colorScheme.onSurface)),
                  const SizedBox(height: AppSpacing.md),
                  _ProfileSummaryCard(
                    name: displayName,
                    age: user?.age,
                    country: user?.country,
                    medicalConditions: user?.medicalConditions,
                  ),
                ],
              ),
            );

            return SingleChildScrollView(
              padding: context.pagePadding,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.maxPageWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RevealOnScroll(index: 0, child: _DashboardHeader(displayName: displayName)),
                      const SizedBox(height: AppSpacing.xxl),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: overview),
                            const SizedBox(width: AppSpacing.xxl),
                            Expanded(flex: 2, child: profile),
                          ],
                        )
                      else ...[
                        overview,
                        const SizedBox(height: AppSpacing.xxl),
                        profile,
                      ],
                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({required this.displayName});

  final String displayName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Welcome back',
                style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.heading1(color: theme.colorScheme.onSurface),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.lg),
        const AppLogo.mark(size: 52),
      ],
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
      tint = AppColors.successBg;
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

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: width,
      child: Material(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.card),
          hoverColor: AppColors.primary0,
          splashColor: AppColors.primary25,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.primary0,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: AppColors.primary300, size: 20),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  title,
                  style: AppTypography.bodyLarge(
                    color: theme.colorScheme.onSurface,
                  ).copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: AppTypography.caption(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({
    required this.name,
    required this.age,
    required this.country,
    required this.medicalConditions,
  });

  final String name;
  final int? age;
  final String? country;
  final String? medicalConditions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasMedicalConditions =
        medicalConditions != null && medicalConditions!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: theme.colorScheme.outline),
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        children: [
          _ProfileRow(
            icon: Icons.person_outline,
            label: 'Name',
            value: name,
          ),
          const Divider(height: AppSpacing.xxl),
          _ProfileRow(
            icon: Icons.cake_outlined,
            label: 'Age',
            value: age != null ? '$age years' : 'Not provided',
          ),
          const Divider(height: AppSpacing.xxl),
          _ProfileRow(
            icon: Icons.public,
            label: 'Country',
            value: country ?? 'Not provided',
          ),
          const Divider(height: AppSpacing.xxl),
          _ProfileRow(
            icon: Icons.health_and_safety_outlined,
            label: 'Medical conditions',
            value: hasMedicalConditions ? medicalConditions!.trim() : 'None',
          ),
        ],
      ),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  const _ProfileRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppTypography.caption(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                value,
                style: AppTypography.body(
                  color: theme.colorScheme.onSurface,
                ).copyWith(fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
