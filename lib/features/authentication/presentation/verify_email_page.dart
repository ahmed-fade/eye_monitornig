import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_snackbar.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/page_body.dart';
import 'auth_provider.dart';

class VerifyEmailPage extends StatefulWidget {
  const VerifyEmailPage({super.key});

  @override
  State<VerifyEmailPage> createState() => _VerifyEmailPageState();
}

class _VerifyEmailPageState extends State<VerifyEmailPage> {
  Timer? _pollTimer;
  Timer? _cooldownTimer;
  int _cooldownSeconds = 0;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted) return;
      final provider = context.read<AuthProvider>();
      if (provider.isLoading) return;
      await provider.refreshEmailVerification(silent: true);
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSeconds = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => _cooldownSeconds = 0);
      } else {
        setState(() => _cooldownSeconds -= 1);
      }
    });
  }

  Future<void> _resend() async {
    final provider = context.read<AuthProvider>();
    final ok = await provider.sendVerificationEmail();
    if (!mounted) return;
    if (ok) {
      showAppSnackBar(
        'Verification email sent. Check your inbox.',
        isSuccess: true,
      );
      _startCooldown();
    }
  }

  Future<void> _checkVerified() async {
    final provider = context.read<AuthProvider>();
    final ok = await provider.refreshEmailVerification();
    if (!mounted) return;
    if (ok) {
      showAppSnackBar('Email verified.', isSuccess: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final email = auth.pendingEmail ?? 'your email address';

    return Scaffold(
      body: PageBody(
        maxWidth: AppSizes.maxFormWidth,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: AppSpacing.xxl),
            const Center(child: AppLogo.full(size: 72)),
            const SizedBox(height: AppSpacing.xxl),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Verify your email',
                    style: AppTypography.heading2(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'We sent a verification link to:',
                    style: AppTypography.body(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    email,
                    style: AppTypography.bodyLarge(
                      color: theme.colorScheme.onSurface,
                    ).copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    'Open the link in your inbox to continue. If you do not see it, check your spam folder.',
                    style: AppTypography.body(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: AppSpacing.lg),
                    Container(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.errorBg,
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        border: Border.all(
                          color: AppColors.errorText.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        auth.errorMessage!,
                        style: AppTypography.body(color: AppColors.errorText),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  ElevatedButton.icon(
                    onPressed: auth.isLoading ? null : _checkVerified,
                    icon: auth.isLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.verified_outlined),
                    label: const Text("I've verified my email"),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: (auth.isLoading || _cooldownSeconds > 0)
                        ? null
                        : _resend,
                    child: Text(
                      _cooldownSeconds > 0
                          ? 'Resend email (${_cooldownSeconds}s)'
                          : 'Resend email',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () async {
                            await context.read<AuthProvider>().logout();
                          },
                    child: const Text('Use a different account'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
