import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/sync/data/supabase_sync_remote.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:dijital_dunyam/features/update/presentation/update_providers.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'sync_providers.g.dart';

/// The cloud side, or `null` without a cloud (tests override it).
@Riverpod(keepAlive: true)
SyncRemote? syncRemote(Ref ref) {
  final client = ref.watch(cloudClientProvider);
  return client == null ? null : SupabaseSyncRemote(client);
}

@Riverpod(keepAlive: true)
SyncStateStore syncStateStore(Ref ref) =>
    SyncStateStore(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
SyncEngine? syncEngine(Ref ref) {
  final remote = ref.watch(syncRemoteProvider);
  if (remote == null) return null;
  return SyncEngine(
    ref.watch(appDatabaseProvider),
    remote,
    ref.watch(coverStoreProvider),
    ref.watch(syncStateStoreProvider),
    appVersion: () async {
      try {
        return (await ref.read(currentVersionProvider.future))?.toString();
      } on Object {
        return null;
      }
    },
  );
}

/// Runs sync while an account is signed in. Triggers: sign in / app start,
/// local edits (debounced), a change from another device (live updates,
/// debounced), app resume, every [periodic] while open, and [syncNow].
/// Runs never overlap; a trigger during a run queues one more.
///
/// Read once at startup (`main.dart`).
// TODO(ios): background sync (BGAppRefreshTask); Android could add it to the
// daily workmanager task. For now: whenever the app is open.
@Riverpod(keepAlive: true)
class SyncController extends _$SyncController {
  static const Duration debounce = Duration(seconds: 3);
  static const Duration periodic = Duration(minutes: 15);

  /// Collects a burst of cloud changes (one upload is many rows) into one run.
  static const Duration liveDebounce = Duration(seconds: 1);

  Timer? _debounce;
  Timer? _liveDebounce;
  StreamSubscription<void>? _live;
  bool _running = false;
  bool _again = false;

  /// The account the controller last synced for.
  String? _userId;

  @override
  SyncStatus build() {
    final engine = ref.watch(syncEngineProvider);
    if (engine == null) return SyncStatus.off;

    final remote = ref.watch(syncRemoteProvider);
    final db = ref.watch(appDatabaseProvider);
    final tables = [for (final t in db.syncedTables) t.actualTableName];
    void listenLive() {
      unawaited(_live?.cancel());
      _live = null;
      _liveDebounce?.cancel();
      final id = _userId;
      if (remote == null || id == null) return;
      _live = remote.remoteChanges(id, tables).listen((_) {
        _liveDebounce?.cancel();
        _liveDebounce = Timer(liveDebounce, requestSync);
      });
    }

    _userId = ref.read(authRepositoryProvider)?.currentUser?.id;
    ref.listen(authUserProvider, (_, next) {
      if (!next.hasValue) return;
      final id = next.value?.id;
      if (id == _userId) return;
      _userId = id;
      listenLive();
      if (id == null) {
        _debounce?.cancel();
        state = SyncStatus.off;
      } else {
        requestSync();
      }
    });
    listenLive();

    final edits = db
        .tableUpdates(TableUpdateQuery.onAllTables(db.syncedTables))
        .listen((_) => _onEdit());
    final lifecycle = AppLifecycleListener(onResume: requestSync);
    final timer = Timer.periodic(periodic, (_) => requestSync());
    ref.onDispose(() {
      _debounce?.cancel();
      _liveDebounce?.cancel();
      unawaited(_live?.cancel());
      timer.cancel();
      lifecycle.dispose();
      unawaited(edits.cancel());
    });

    if (_userId == null) return SyncStatus.off;
    // After build: `state` is not readable inside it.
    scheduleMicrotask(() async {
      await _loadLastSynced();
      await _run();
    });
    return const SyncStatus(phase: SyncPhase.idle);
  }

  Future<void> _loadLastSynced() async {
    final last = await ref.read(syncStateStoreProvider).lastSyncedAt();
    if (last != null && state.lastSyncedAt == null && ref.mounted) {
      state = state.copyWith(phase: state.phase, lastSyncedAt: last);
    }
  }

  /// A synced table changed (a user edit, or a run's own writes): after a
  /// pause, sync if anything waits for upload.
  void _onEdit() {
    if (_userId == null) return;
    _debounce?.cancel();
    _debounce = Timer(debounce, () => unawaited(_runIfDirty()));
  }

  Future<void> _runIfDirty() async {
    if (_running) {
      // Checked again once the run is over.
      _onEdit();
      return;
    }
    final engine = ref.read(syncEngineProvider);
    final userId = _userId;
    if (engine != null && userId != null && await engine.hasDirtyRows(userId)) {
      await _run();
    }
  }

  /// Starts a run now (or right after the current one).
  void requestSync() => unawaited(_run());

  /// Manual "sync now"; completes when the run (and a queued one) ends.
  Future<void> syncNow() => _run();

  Future<void> _run() async {
    final engine = ref.read(syncEngineProvider);
    final user = ref.read(authRepositoryProvider)?.currentUser;
    if (engine == null || user == null || !ref.mounted) return;
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    state = state.copyWith(phase: SyncPhase.syncing);
    try {
      final result = await engine.run(user.id);
      debugPrint('Sync: $result');
      if (ref.mounted) {
        state = state.copyWith(
          phase: SyncPhase.idle,
          lastSyncedAt: clock.now(),
        );
      }
    } on SyncException catch (e) {
      debugPrint('Sync failed: $e');
      if (ref.mounted) {
        state = state.copyWith(phase: SyncPhase.failed, failure: e.failure);
      }
    } on Object catch (e, s) {
      debugPrint('Sync failed: $e\n$s');
      if (ref.mounted) {
        state = state.copyWith(
          phase: SyncPhase.failed,
          failure: SyncFailure.server,
        );
      }
    } finally {
      _running = false;
    }
    if (_again) {
      _again = false;
      await _run();
    }
  }
}
