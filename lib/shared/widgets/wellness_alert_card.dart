import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/app_snackbar.dart';
import '../../features/predictions/domain/fatigue_alert_engine.dart';

/// Shows a [WellnessAlert] as a floating card: coloured icon badge, a clear
/// headline, a plain-language instruction, the suggested break length, and
/// two actions ("Got it" / "Remind me later").
void showWellnessAlertCard(
  WellnessAlert alert, {
  VoidCallback? onAcknowledge,
  VoidCallback? onSnooze,
  Duration duration = const Duration(seconds: 15),
}) {
  final messenger = rootScaffoldMessengerKey.currentState;
  if (messenger == null) return;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: duration,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.all(AppSpacing.lg),
        content: WellnessAlertCard(
          alert: alert,
          onGotIt: () {
            messenger.hideCurrentSnackBar();
            onAcknowledge?.call();
          },
          onSnooze: onSnooze == null
              ? null
              : () {
                  messenger.hideCurrentSnackBar();
                  onSnooze();
                },
        ),
      ),
    );
}

class _Style {
  const _Style(this.accent, this.tint, this.icon);
  final Color accent;
  final Color tint;
  final IconData icon;
}

_Style _styleOf(WellnessAlertKind kind) => switch (kind) {
  WellnessAlertKind.fatigueBreak => const _Style(
    AppColors.primary300,
    AppColors.primary0,
    Icons.visibility_off_rounded,
  ),
  WellnessAlertKind.fatigueUrgent => const _Style(
    AppColors.errorText,
    AppColors.errorBg,
    Icons.self_improvement_rounded,
  ),
  WellnessAlertKind.screenTime => const _Style(
    AppColors.secondary200,
    AppColors.secondary0,
    Icons.timer_outlined,
  ),
  WellnessAlertKind.weakSignal => const _Style(
    AppColors.infoText,
    AppColors.infoBg,
    Icons.sensors_off_rounded,
  ),
};

class WellnessAlertCard extends StatelessWidget {
  const WellnessAlertCard({
    super.key,
    required this.alert,
    required this.onGotIt,
    this.onSnooze,
  });

  final WellnessAlert alert;
  final VoidCallback onGotIt;
  final VoidCallback? onSnooze;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = _styleOf(alert.kind);
    final isDark = theme.brightness == Brightness.dark;

    return Semantics(
      liveRegion: true,
      label: '${alert.title}. ${alert.message}',
      child: Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.card + 4),
          border: Border.all(color: style.accent.withValues(alpha: 0.35)),
          boxShadow: AppShadows.soft,
        ),
        clipBehavior: Clip.antiAlias,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 5, color: style.accent),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? style.accent.withValues(alpha: 0.18)
                                  : style.tint,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              style.icon,
                              color: style.accent,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  alert.title,
                                  style: AppTypography.heading3(
                                    color: theme.colorScheme.onSurface,
                                  ).copyWith(fontSize: 16),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  alert.message,
                                  style: AppTypography.body(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          if (alert.breakMinutes != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: style.accent.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(
                                  AppRadius.pill,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.coffee_rounded,
                                    size: 14,
                                    color: style.accent,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${alert.breakMinutes} min break',
                                    style: TextStyle(
                                      color: style.accent,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Spacer(),
                          if (onSnooze != null)
                            TextButton(
                              onPressed: onSnooze,
                              child: const Text('Remind me later'),
                            ),
                          FilledButton(
                            onPressed: onGotIt,
                            style: FilledButton.styleFrom(
                              backgroundColor: style.accent,
                              foregroundColor: Colors.white,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Got it'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
