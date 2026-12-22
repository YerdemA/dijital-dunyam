import 'package:flutter/foundation.dart';

/// Why a sync run failed.
enum SyncFailure {
  /// No connection; retried on the next trigger.
  network,

  /// The session is no longer valid (sign in again).
  auth,

  /// The server refused or failed (logged).
  server,

  /// The account reached its cloud row or image limit
  /// (`supabase/migrations/*_quotas_realtime.sql`).
  quota,
}

class SyncException implements Exception {
  const new(this.failure, [this.detail]);

  final SyncFailure failure;

  /// Developer-facing reason (logs only).
  final String? detail;

  @override
  String toString() => 'SyncException($failure, $detail)';
}

/// Position in a table's change feed: the last row seen, ordered by server
/// time then id.
@immutable
class SyncCursor {
  const new({required this.at, required this.id});

  /// `server_updated_at` (UTC ISO 8601).
  final String at;
  final String id;

  @override
  bool operator ==(Object other) =>
      other is SyncCursor && other.at == at && other.id == id;

  @override
  int get hashCode => Object.hash(at, id);
}

/// The cloud side of sync (rows by table name, raw JSON values).
abstract interface class SyncRemote {
  /// Inserts or updates [rows]; an older copy never overwrites a newer one
  /// (server trigger). Throws [SyncException].
  Future<void> upsert(String table, List<Map<String, Object?>> rows);

  /// Rows changed after [after] (all when `null`), oldest first, at most
  /// [limit]. [after] with an empty id means "strictly after that time".
  /// Rows of the shared project [projectId], or the user's personal ones.
  Future<List<Map<String, Object?>>> changes(
    String table, {
    required SyncCursor? after,
    required int limit,
    String? projectId,
  });

  /// Those of [ids] that [userId]'s account has in [table]. Throws when
  /// another account is signed in.
  Future<Set<String>> ownIds(String userId, String table, Set<String> ids);

  /// User ids of a project's participants.
  Future<List<String>> projectMembers(String projectId);

  /// The user's stored cover images: file name → upload time.
  Future<Map<String, DateTime>> listCovers(String userId);

  Future<void> uploadCover(String userId, String name, Uint8List bytes);

  /// `null` when the file is not there.
  Future<Uint8List?> downloadCover(String userId, String name);

  Future<void> deleteCovers(String userId, List<String> names);

  /// Fires when one of [userId]'s rows — or, with [projectId], any row of
  /// that shared project — in [tables] changes in the cloud
  /// (live updates; this device's own uploads may fire it too). Never
  /// fires when the cloud cannot push changes; listening is cheap.
  Stream<void> remoteChanges(
    String userId,
    List<String> tables, {
    String? projectId,
  });
}

/// What one sync run moved.
@immutable
class SyncResult {
  const new({
    this.pushed = 0,
    this.pulled = 0,
    this.coversUploaded = 0,
    this.coversDownloaded = 0,
    this.skipped = 0,
  });

  final int pushed;

  /// Rows the cloud changed here (added or updated).
  final int pulled;
  final int coversUploaded;
  final int coversDownloaded;

  /// Cloud rows that could not be stored here (logged).
  final int skipped;

  @override
  String toString() =>
      'SyncResult(pushed: $pushed, pulled: $pulled, covers up: '
      '$coversUploaded, down: $coversDownloaded, skipped: $skipped)';
}

enum SyncPhase {
  /// No cloud in this build, or nobody signed in.
  off,
  idle,
  syncing,
  failed,
}

@immutable
class SyncStatus {
  const new({required this.phase, this.lastSyncedAt, this.failure});

  static const SyncStatus off = SyncStatus(phase: SyncPhase.off);

  final SyncPhase phase;

  /// Last successful run (UTC).
  final DateTime? lastSyncedAt;

  /// Set when [phase] is [SyncPhase.failed].
  final SyncFailure? failure;

  SyncStatus copyWith({
    required SyncPhase phase,
    DateTime? lastSyncedAt,
    SyncFailure? failure,
  }) => SyncStatus(
    phase: phase,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    failure: failure,
  );

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.phase == phase &&
      other.lastSyncedAt == lastSyncedAt &&
      other.failure == failure;

  @override
  int get hashCode => Object.hash(phase, lastSyncedAt, failure);
}
