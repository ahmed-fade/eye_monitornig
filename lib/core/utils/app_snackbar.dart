import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

final GlobalKey<ScaffoldMessengerState> rootScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Shows a SweetAlert-style floating alert: surface card, colored icon in a
/// tinted circle and a colored border instead of plain text.
void showAppSnackBar(
  String message, {
  bool isSuccess = false,
  bool isError = false,
}) {
  final messenger = rootScaffoldMessengerKey.currentState;
  if (messenger == null) return;

  final theme = Theme.of(messenger.context);
  final accent = isError
      ? AppColors.errorText
      : isSuccess
          ? AppColors.successText
          : AppColors.infoText;
  final tint = isError
      ? AppColors.errorBg
      : isSuccess
          ? AppColors.successBg
          : AppColors.infoBg;
  final icon = isError
      ? Icons.close_rounded
      : isSuccess
          ? Icons.check_rounded
          : Icons.info_rounded;

  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
        content: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
            boxShadow: AppShadows.soft,
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
                child: Icon(icon, color: accent, size: 18),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: AppTypography.body(color: theme.colorScheme.onSurface)
                      .copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
}
