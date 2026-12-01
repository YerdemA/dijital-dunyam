import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_page.dart';
import 'package:dijital_dunyam/features/settings/presentation/settings_page.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_router.g.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// App router: four tabs in a [StatefulShellRoute] (each keeps its own
/// navigation stack) plus full-screen routes on the root navigator.
@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.today,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AdaptiveScaffold(navigationShell: navigationShell),
        branches: [
          _branch(AppRoutes.today, const TodayPage()),
          _branch(AppRoutes.calendar, const CalendarPage()),
          _branch(AppRoutes.routines, const RoutinesPage()),
          _branch(AppRoutes.library, const LibraryPage()),
        ],
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsPage(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

StatefulShellBranch _branch(String path, Widget page) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        pageBuilder: (context, state) => NoTransitionPage(child: page),
      ),
    ],
  );
}
