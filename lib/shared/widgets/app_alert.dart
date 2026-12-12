import 'package:art_sweetalert_new/art_sweetalert_new.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

enum AppAlertType { success, error, warning, info }

/// SweetAlert-style alerts built on the `art_sweetalert_new` package.
///
/// Keeps one app-level API (title, short message, confirm/cancel actions)
/// while the package renders the animated SweetAlert dialog itself.
class AppAlert {
  AppAlert._();

  static ArtAlertType _packageType(AppAlertType type) => switch (type) {
        AppAlertType.success => ArtAlertType.success,
        AppAlertType.error => ArtAlertType.error,
        AppAlertType.warning => ArtAlertType.warning,
        AppAlertType.info => ArtAlertType.info,
      };

  static Color _accent(AppAlertType type) => switch (type) {
        AppAlertType.success => AppColors.successText,
        AppAlertType.error => AppColors.errorText,
        AppAlertType.warning => AppColors.warningText,
        AppAlertType.info => AppColors.infoText,
      };

  static Future<void> show(
    BuildContext context, {
    required AppAlertType type,
    required String title,
    String? message,
    String confirmText = 'OK',
    VoidCallback? onConfirm,
    String? cancelText,
    VoidCallback? onCancel,
    VoidCallback? onDismiss,
  }) async {
    final theme = Theme.of(context);
    final accent = _accent(type);

    final confirmed = await ArtSweetAlert.show<bool>(
      context: context,
      type: _packageType(type),
      title: Text(
        title,
        textAlign: TextAlign.center,
        style: AppTypography.heading3(color: theme.colorScheme.onSurface),
      ),
      content: (message == null || message.trim().isEmpty)
          ? null
          : Text(
              message,
              textAlign: TextAlign.center,
              style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
            ),
      backgroundColor: theme.colorScheme.surface,
      borderRadius: AppRadius.card,
      iconSize: 72,
      actions: [
        if (cancelText != null)
          ArtAlertButton(
            onPressed: () => Navigator.of(context).pop(false),
            backgroundColor: theme.colorScheme.surfaceContainerLow,
            textColor: theme.colorScheme.onSurfaceVariant,
            borderRadius: AppRadius.pill,
            child: Text(cancelText),
          ),
        ArtAlertButton(
          onPressed: () => Navigator.of(context).pop(true),
          backgroundColor: accent,
          textColor: Colors.white,
          borderRadius: AppRadius.pill,
          child: Text(confirmText),
        ),
      ],
    );

    if (confirmed == true) {
      onConfirm?.call();
    } else {
      onCancel?.call();
    }
    onDismiss?.call();
  }

  static Future<void> success(
    BuildContext context, {
    required String title,
    String? message,
    String confirmText = 'OK',
    VoidCallback? onConfirm,
    VoidCallback? onDismiss,
  }) =>
      show(
        context,
        type: AppAlertType.success,
        title: title,
        message: message,
        confirmText: confirmText,
        onConfirm: onConfirm,
        onDismiss: onDismiss,
      );

  static Future<void> error(
    BuildContext context, {
    required String title,
    String? message,
    String confirmText = 'OK',
    String? cancelText,
    VoidCallback? onConfirm,
    VoidCallback? onCancel,
    VoidCallback? onDismiss,
  }) =>
      show(
        context,
        type: AppAlertType.error,
        title: title,
        message: message,
        confirmText: confirmText,
        cancelText: cancelText,
        onConfirm: onConfirm,
        onCancel: onCancel,
        onDismiss: onDismiss,
      );

  static Future<void> warning(
    BuildContext context, {
    required String title,
    String? message,
    String confirmText = 'OK',
    VoidCallback? onConfirm,
    VoidCallback? onDismiss,
  }) =>
      show(
        context,
        type: AppAlertType.warning,
        title: title,
        message: message,
        confirmText: confirmText,
        onConfirm: onConfirm,
        onDismiss: onDismiss,
      );

  static Future<void> info(
    BuildContext context, {
    required String title,
    String? message,
    String confirmText = 'OK',
    VoidCallback? onConfirm,
    VoidCallback? onDismiss,
  }) =>
      show(
        context,
        type: AppAlertType.info,
        title: title,
        message: message,
        confirmText: confirmText,
        onConfirm: onConfirm,
        onDismiss: onDismiss,
      );
}
