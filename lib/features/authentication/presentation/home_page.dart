import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_logo.dart';
import '../../../shared/widgets/page_body.dart';
import 'auth_provider.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Eye Monitoring'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              await authProvider.logout();
            },
          ),
        ],
      ),
      body: PageBody(
        maxWidth: AppSizes.maxFormWidth,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: AppSpacing.xxl),
            const AppLogo.mark(size: 72),
            const SizedBox(height: AppSpacing.lg),
            Text(
              'Welcome to Eye Monitoring!',
              textAlign: TextAlign.center,
              style: AppTypography.heading2(color: theme.colorScheme.onSurface),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              user?.email ?? '',
              style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
            ),
            if (user?.displayName != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                user!.displayName!,
                style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            Text(
              'You are successfully logged in.',
              style: AppTypography.body(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
