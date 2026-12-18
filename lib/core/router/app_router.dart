import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/authentication/presentation/auth_provider.dart';
import '../../features/authentication/presentation/auth_page.dart';
import '../../features/authentication/presentation/profile_setup_page.dart';
import '../../features/authentication/presentation/splash_page.dart';
import '../../features/authentication/presentation/verify_email_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/device/presentation/device_page.dart';
import '../../features/monitoring/presentation/monitoring_page.dart';
import '../../features/predictions/presentation/prediction_page.dart';
import '../../features/history/presentation/history_page.dart';
import '../../features/history/presentation/session_detail_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../shared/widgets/app_bottom_nav_bar.dart';
import '../../shared/utils/responsive_layout.dart';
import '../config/app_config.dart';
import '../theme/app_colors.dart';
import 'app_routes.dart';

class AppRouter {
  final AuthProvider authProvider;

  AppRouter({required this.authProvider});

  late final GoRouter _router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: authProvider,
    redirect: _globalRedirect,
    routes: [
      GoRoute(
        path: AppRoutes.splash,
        pageBuilder: (context, state) => _fadePage(
          state,
          const SplashPage(),
          duration: const Duration(milliseconds: 450),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        pageBuilder: (context, state) => _fadePage(
          state,
          const AuthPage(),
          duration: const Duration(milliseconds: 450),
        ),
      ),
      GoRoute(
        path: AppRoutes.verifyEmail,
        builder: (context, state) => const VerifyEmailPage(),
      ),
      GoRoute(
        path: AppRoutes.onboarding,
        builder: (context, state) => const ProfileSetupPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainNavigationShell(child: child),
        routes: [
          GoRoute(
            path: AppRoutes.dashboard,
            builder: (context, state) => const DashboardPage(),
          ),
          GoRoute(
            path: AppRoutes.device,
            builder: (context, state) => const DevicePage(),
          ),
          GoRoute(
            path: AppRoutes.monitoring,
            builder: (context, state) => const MonitoringPage(),
          ),
          GoRoute(
            path: AppRoutes.predictions,
            builder: (context, state) => const PredictionPage(),
          ),
          GoRoute(
            path: AppRoutes.serverDashboard,
            builder: (context, state) => const PredictionPage(),
          ),
          GoRoute(
            path: AppRoutes.history,
            builder: (context, state) => const HistoryPage(),
            routes: [
              GoRoute(
                path: ':sessionId',
                builder: (context, state) => SessionDetailPage(
                  sessionId: state.pathParameters['sessionId'] ?? '',
                ),
              ),
            ],
          ),
          GoRoute(
            path: AppRoutes.settings,
            builder: (context, state) => const SettingsPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline,
              size: 64,
              color: AppColors.errorText,
            ),
            const SizedBox(height: 16),
            Text(
              'Page not found',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              state.uri.toString(),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    ),
  );

  GoRouter get router => _router;

  CustomTransitionPage<void> _fadePage(
    GoRouterState state,
    Widget child, {
    required Duration duration,
  }) {
    return CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: duration,
      reverseTransitionDuration: duration,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
    );
  }

  String? _globalRedirect(BuildContext context, GoRouterState state) {
    final path = state.uri.path;
    final status = authProvider.status;

    final isOnSplash = path == AppRoutes.splash;
    final isOnLogin = path == AppRoutes.login;
    final isOnVerifyEmail = path == AppRoutes.verifyEmail;
    final isOnOnboarding = path == AppRoutes.onboarding;

    // The intro splash always runs to completion; it decides when to leave.
    if (isOnSplash) return null;

    if (status == AuthStatus.unknown || status == AuthStatus.loading) {
      // Stay on the splash until its intro finishes, and never bounce the
      // login page back mid-sign-in while auth is still resolving.
      return (isOnSplash || isOnLogin) ? null : AppRoutes.splash;
    }

    if (status == AuthStatus.emailNotVerified) {
      return isOnVerifyEmail ? null : AppRoutes.verifyEmail;
    }

    if (status == AuthStatus.authenticated) {
      if (!authProvider.isProfileComplete) {
        return isOnOnboarding ? null : AppRoutes.onboarding;
      }

      if (isOnLogin || isOnVerifyEmail || isOnOnboarding) {
        return AppRoutes.dashboard;
      }

      return null;
    }

    return isOnLogin ? null : AppRoutes.login;
  }
}

class MainNavigationShell extends StatelessWidget {
  final Widget child;

  const MainNavigationShell({super.key, required this.child});

  List<AppNavDestination> get _destinations =>
      AppConfig.eogServerBaseUrl.isNotEmpty
      ? const [
          AppNavDestination(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: 'Home',
          ),
          AppNavDestination(
            icon: Icons.cloud_outlined,
            selectedIcon: Icons.cloud,
            label: 'Server',
          ),
          AppNavDestination(
            icon: Icons.history_outlined,
            selectedIcon: Icons.history,
            label: 'History',
          ),
          AppNavDestination(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: 'Settings',
          ),
        ]
      : const [
          AppNavDestination(
            icon: Icons.dashboard_outlined,
            selectedIcon: Icons.dashboard,
            label: 'Home',
          ),
          AppNavDestination(
            icon: Icons.bluetooth_outlined,
            selectedIcon: Icons.bluetooth,
            label: 'Device',
          ),
          AppNavDestination(
            icon: Icons.monitor_heart_outlined,
            selectedIcon: Icons.monitor_heart,
            label: 'Monitor',
          ),
          AppNavDestination(
            icon: Icons.insights_outlined,
            selectedIcon: Icons.insights,
            label: 'Results',
          ),
          AppNavDestination(
            icon: Icons.history_outlined,
            selectedIcon: Icons.history,
            label: 'History',
          ),
          AppNavDestination(
            icon: Icons.settings_outlined,
            selectedIcon: Icons.settings,
            label: 'Settings',
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final selected = _calculateSelectedIndex(context);
    final useRail = !context.isCompact || context.isLandscape;
    if (useRail) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: selected,
                onDestinationSelected: (index) => _onItemTapped(index, context),
                labelType: context.isExpanded
                    ? NavigationRailLabelType.none
                    : NavigationRailLabelType.selected,
                extended: context.isExpanded,
                destinations: [
                  for (final d in _destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: child),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      body: child,
      bottomNavigationBar: AppBottomNavBar(
        selectedIndex: selected,
        onDestinationSelected: (index) => _onItemTapped(index, context),
        destinations: _destinations,
      ),
    );
  }

  int _calculateSelectedIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;

    if (location == AppRoutes.dashboard) return 0;
    if (AppConfig.eogServerBaseUrl.isNotEmpty) {
      if (location == AppRoutes.serverDashboard ||
          location == AppRoutes.predictions)
        return 1;
      if (location.startsWith(AppRoutes.history)) return 2;
      if (location == AppRoutes.settings) return 3;
    } else {
      if (location == AppRoutes.device) return 1;
      if (location == AppRoutes.monitoring) return 2;
      if (location == AppRoutes.predictions) return 3;
      if (location.startsWith(AppRoutes.history)) return 4;
      if (location == AppRoutes.settings) return 5;
    }

    return 0;
  }

  void _onItemTapped(int index, BuildContext context) {
    if (AppConfig.eogServerBaseUrl.isNotEmpty) {
      switch (index) {
        case 0:
          context.go(AppRoutes.dashboard);
          break;
        case 1:
          context.go(AppRoutes.serverDashboard);
          break;
        case 2:
          context.go(AppRoutes.history);
          break;
        case 3:
          context.go(AppRoutes.settings);
          break;
      }
      return;
    }
    switch (index) {
      case 0:
        context.go(AppRoutes.dashboard);
        break;
      case 1:
        context.go(AppRoutes.device);
        break;
      case 2:
        context.go(AppRoutes.monitoring);
        break;
      case 3:
        context.go(AppRoutes.predictions);
        break;
      case 4:
        context.go(AppRoutes.history);
        break;
      case 5:
        context.go(AppRoutes.settings);
        break;
    }
  }
}
