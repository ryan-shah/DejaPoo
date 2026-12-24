import 'package:go_router/go_router.dart';

import '../../domain/wrapped.dart';
import '../../features/home/home_screen.dart';
import '../../features/reports/reports_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/wrapped/wrapped_screen.dart';
import 'scaffold_with_nav_bar.dart';

abstract final class AppRoutes {
  static const String home = '/';
  static const String reports = '/reports';
  static const String settings = '/settings';

  /// The end-of-year recap. Only reachable in season.
  static const String wrapped = '/wrapped';
}

/// Where opening [AppRoutes.wrapped] at local time [now] should go instead, or
/// null to let it open.
String? wrappedRedirect(DateTime now) =>
    wrappedYearFor(now) == null ? AppRoutes.home : null;

final GoRouter appRouter = GoRouter(
  initialLocation: AppRoutes.home,
  routes: [
    // Outside the shell: the recap is full-screen, without the nav bar.
    GoRoute(
      path: AppRoutes.wrapped,
      redirect: (context, state) => wrappedRedirect(DateTime.now()),
      builder: (context, state) => const WrappedScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          ScaffoldWithNavBar(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.home,
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.reports,
              builder: (context, state) => const ReportsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.settings,
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
  ],
);
