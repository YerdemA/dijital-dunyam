import 'dart:async';

import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/projects/data/project_cloud_service.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'projects_providers.g.dart';

/// Shared projects on the server, or `null` without a cloud.
@Riverpod(keepAlive: true)
ProjectCloud? projectCloud(Ref ref) {
  final client = ref.watch(cloudClientProvider);
  return client == null ? null : ProjectCloudService(client);
}

@Riverpod(keepAlive: true)
ProjectsRepository projectsRepository(Ref ref) => ProjectsRepository(
  ref.watch(appDatabaseProvider),
  ref.watch(projectCloudProvider),
);

@Riverpod(keepAlive: true)
Stream<List<ProjectAccess>> projects(Ref ref) =>
    ref.watch(projectsRepositoryProvider).watchProjects();

/// The project every module currently shows; `null` = the personal space.
@Riverpod(keepAlive: true)
Stream<ProjectAccess?> activeProject(Ref ref) =>
    ref.watch(projectsRepositoryProvider).watchActiveProject();

/// Id of the user projects sync as (e-mail account or anonymous); changes
/// with sign in / sign out.
@Riverpod(keepAlive: true)
Stream<String?> projectUserId(Ref ref) {
  final client = ref.watch(cloudClientProvider);
  if (client == null) return Stream.value(null);
  return client.auth.onAuthStateChange
      .map((state) => state.session?.user.id)
      .distinct();
}

/// Keeps the open project in sync, also for participants without an e-mail
/// account (personal data has its own `SyncController`). Runs when a project
/// is opened, after local edits, on live changes, on app resume and every
/// [periodic]; never two at a time.
///
/// Listened to by the app (`app.dart`): a provider nobody listens to is not
/// rebuilt when another project is opened.
@Riverpod(keepAlive: true)
class ProjectSyncController extends _$ProjectSyncController {
  static const Duration debounce = Duration(seconds: 1);
  static const Duration periodic = Duration(minutes: 15);

  Timer? _debounce;
  bool _running = false;
  bool _again = false;

  @override
  void build() {
    final engine = ref.watch(syncEngineProvider);
    final remote = ref.watch(syncRemoteProvider);
    final userId = ref.watch(projectUserIdProvider).value;
    final projectId = ref.watch(
      activeProjectProvider.select((p) => p.value?.id),
    );
    if (engine == null || remote == null) return;
    if (userId == null || projectId == null) return;

    void schedule() {
      _debounce?.cancel();
      _debounce = Timer(
        debounce,
        () => unawaited(_run(engine, projectId, userId)),
      );
    }

    final db = ref.watch(appDatabaseProvider);
    final live = remote
        .remoteChanges(userId, [
          for (final t in db.syncedTables) t.actualTableName,
        ], projectId: projectId)
        .listen((_) => schedule());
    final edits = db
        .tableUpdates(TableUpdateQuery.onAllTables(db.syncedTables))
        .listen((_) async {
          final waiting = await engine.hasDirtyProjectRows(projectId);
          if (waiting && ref.mounted) schedule();
        });
    final lifecycle = AppLifecycleListener(onResume: schedule);
    final timer = Timer.periodic(periodic, (_) => schedule());
    ref.onDispose(() {
      _debounce?.cancel();
      timer.cancel();
      lifecycle.dispose();
      unawaited(live.cancel());
      unawaited(edits.cancel());
    });
    unawaited(_run(engine, projectId, userId));
  }

  Future<void> _run(SyncEngine engine, String projectId, String userId) async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      final result = await _sync(engine, projectId, userId);
      debugPrint('Project sync: $result');
    } on Object catch (e, s) {
      // Offline etc.: the next trigger tries again.
      debugPrint('Project sync failed: $e\n$s');
    } finally {
      _running = false;
    }
    if (!_again) return;
    _again = false;
    // Back to `build`: the queued run may be for a project opened meanwhile.
    if (ref.mounted) ref.invalidateSelf();
  }

  Future<SyncResult> _sync(
    SyncEngine engine,
    String projectId,
    String userId,
  ) async {
    final projects = ref.read(projectsRepositoryProvider);
    Future<SyncResult> run() async {
      final project = await projects.getProject(projectId);
      return await engine.syncProject(
        projectId,
        userId,
        canEdit: project?.role.canEdit ?? false,
      );
    }

    try {
      return await run();
    } on SyncException catch (e) {
      if (e.failure != SyncFailure.auth) rethrow;
      // The role may have changed on the server: ask once, then follow it.
      await projects.refresh();
      return await run();
    }
  }
}
