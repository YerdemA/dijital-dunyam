import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/features/auth/presentation/auth_page.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/contact_import_page.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_page.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holidays_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_editor_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagrams_page.dart';
import 'package:dijital_dunyam/features/legal/presentation/privacy_policy_page.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/collection_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/item_form_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_page.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/onboarding_controller.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/welcome_page.dart';
import 'package:dijital_dunyam/features/projects/presentation/project_detail_page.dart';
import 'package:dijital_dunyam/features/projects/presentation/projects_page.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_form_page.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_page.dart';
import 'package:dijital_dunyam/features/search/presentation/search_page.dart';
import 'package:dijital_dunyam/features/settings/presentation/settings_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_editor_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_page.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_form_page.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_page.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:dijital_dunyam/features/update/presentation/update_widgets.dart';
import 'package:dijital_dunyam/features/whats_new/presentation/whats_new.dart';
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
    // First launch: the introduction before anything else.
    redirect: (context, state) {
      final done = ref.read(onboardingControllerProvider);
      final atWelcome = state.matchedLocation == AppRoutes.welcome;
      // Signing in is offered from the introduction's last page.
      final signingIn =
          state.matchedLocation == AppRoutes.signIn ||
          state.matchedLocation == AppRoutes.privacy;
      if (!done && !atWelcome && !signingIn) return AppRoutes.welcome;
      if (done && atWelcome) return AppRoutes.today;
      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WelcomePage(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => UpdateNotice(
          child: WhatsNewNotice(
            child: AdaptiveScaffold(navigationShell: navigationShell),
          ),
        ),
        branches: [
          _branch(AppRoutes.today, const TodayPage()),
          _branch(
            AppRoutes.calendar,
            const CalendarPage(),
            routes: [
              // Full screen above the navigation bar.
              GoRoute(
                path: 'events/:eventId',
                parentNavigatorKey: _rootNavigatorKey,
                builder: (context, state) {
                  final id = state.pathParameters['eventId']!;
                  final query = state.uri.queryParameters;
                  final date = DateTime.tryParse(
                    query[AppRoutes.eventDateParam] ?? '',
                  );
                  return EventFormPage(
                    eventId: id == AppRoutes.newEventId ? null : id,
                    initialDay: date == null
                        ? null
                        : DateTime.utc(date.year, date.month, date.day),
                    initialMinute: int.tryParse(
                      query[AppRoutes.eventMinuteParam] ?? '',
                    ),
                    occurrenceStart: DateTime.tryParse(
                      query[AppRoutes.eventOccurrenceParam] ?? '',
                    ),
                  );
                },
              ),
            ],
          ),
          _branch(
            AppRoutes.routines,
            const RoutinesPage(),
            routes: [
              // Full screen above the navigation bar.
              GoRoute(
                path: ':routineId',
                parentNavigatorKey: _rootNavigatorKey,
                builder: (context, state) {
                  final id = state.pathParameters['routineId']!;
                  return RoutineFormPage(
                    routineId: id == AppRoutes.newRoutineId ? null : id,
                  );
                },
              ),
            ],
          ),
          _branch(
            AppRoutes.library,
            const LibraryPage(),
            routes: [
              GoRoute(
                path: 'projects',
                builder: (context, state) => const ProjectsPage(),
                routes: [
                  GoRoute(
                    path: ':projectId',
                    builder: (context, state) => ProjectDetailPage(
                      projectId: state.pathParameters['projectId']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'notes',
                builder: (context, state) => const NotesPage(),
                routes: [
                  // Full screen above the navigation bar.
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return NoteEditorPage(
                        noteId: id == AppRoutes.newNoteId ? null : id,
                      );
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'people',
                builder: (context, state) => const PeoplePage(),
                routes: [
                  // Full screen above the navigation bar.
                  GoRoute(
                    path: 'import',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => const ContactImportPage(),
                  ),
                ],
              ),
              GoRoute(
                path: 'tasks',
                builder: (context, state) => const TasksPage(),
              ),
              GoRoute(
                path: 'diagrams',
                builder: (context, state) => const DiagramsPage(),
                routes: [
                  // Full screen above the navigation bar.
                  GoRoute(
                    path: ':diagramId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) => DiagramEditorPage(
                      diagramId: state.pathParameters['diagramId']!,
                    ),
                  ),
                ],
              ),
              GoRoute(
                path: 'tables',
                builder: (context, state) => const TablesPage(),
                routes: [
                  // Full screen above the navigation bar.
                  GoRoute(
                    path: ':gridId',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) =>
                        GridEditorPage(gridId: state.pathParameters['gridId']!),
                  ),
                ],
              ),
              GoRoute(
                path: 'lists',
                builder: (context, state) => const ListsPage(),
                routes: [
                  GoRoute(
                    path: ':collectionId',
                    builder: (context, state) => CollectionPage(
                      collectionId: state.pathParameters['collectionId']!,
                    ),
                    routes: [
                      // Full screen above the navigation bar.
                      GoRoute(
                        path: 'items/:itemId',
                        parentNavigatorKey: _rootNavigatorKey,
                        builder: (context, state) {
                          final id = state.pathParameters['itemId']!;
                          return ItemFormPage(
                            collectionId: state.pathParameters['collectionId']!,
                            itemId: id == AppRoutes.newItemId ? null : id,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/people/:personId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['personId']!;
          return PersonFormPage(
            personId: id == AppRoutes.newPersonId ? null : id,
          );
        },
      ),
      GoRoute(
        path: '/tasks/:taskId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['taskId']!;
          final date = DateTime.tryParse(
            state.uri.queryParameters[AppRoutes.taskDateParam] ?? '',
          );
          return TaskFormPage(
            taskId: id == AppRoutes.newTaskId ? null : id,
            initialDay: date == null
                ? null
                : DateTime.utc(date.year, date.month, date.day),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: AppRoutes.signIn,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AuthPage(),
      ),
      GoRoute(
        path: AppRoutes.holidays,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const HolidaysPage(),
      ),
      GoRoute(
        path: AppRoutes.whatsNew,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const WhatsNewPage(),
      ),
      GoRoute(
        path: AppRoutes.privacy,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PrivacyPolicyPage(),
      ),
      GoRoute(
        path: AppRoutes.search,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SearchPage(),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
}

StatefulShellBranch _branch(
  String path,
  Widget page, {
  List<RouteBase> routes = const [],
}) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        pageBuilder: (context, state) => NoTransitionPage(child: page),
        routes: routes,
      ),
    ],
  );
}
