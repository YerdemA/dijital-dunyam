import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/row_merge.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

/// One sync run between the device database and the cloud:
///
/// 1. every local row is given to the account (guest rows, new rows);
/// 2. covers the cloud lacks are uploaded (before the rows that use them);
/// 3. dirty rows are pushed, table by table, parents first;
/// 4. rows the cloud changed since the last run are pulled and merged —
///    the newer `updated_at` wins, deletes travel as `deleted_at`;
/// 5. missing covers are downloaded; covers no row uses (older than a day)
///    are removed on both sides.
///
/// Safe to repeat: every step is idempotent, so a run cut short by a lost
/// connection just continues next time.
class SyncEngine {
  new(this._db, this._remote, this._covers, this._state, {this.appVersion});

  /// The running app's version; a new one pulls everything once
  /// ([SyncStateStore.repullAfterUpdate]).
  final Future<String?> Function()? appVersion;

  final AppDatabase _db;
  final SyncRemote _remote;
  final CoverStore _covers;
  final SyncStateStore _state;

  static const int pushBatch = 200;
  static const int pullPage = 500;

  /// Pulls look back this far: a row stamped by a server transaction that
  /// committed late still shows up.
  static const Duration pullOverlap = Duration(minutes: 2);

  /// Unused covers younger than this stay: the row using a just-picked or
  /// just-uploaded cover may not be saved / pulled yet.
  static const Duration orphanAge = Duration(days: 1);

  Future<SyncResult> run(String userId) async {
    await _state.useOwner(userId);
    await _db.claimLocalData(userId);
    final version = await appVersion?.call();
    if (version != null) await _state.repullAfterUpdate(version);

    final remoteCovers = await _remote.listCovers(userId);
    final up = await _uploadCovers(userId, remoteCovers);
    final pushed = await _push(userId);
    final (pulled, skipped) = await _pull();
    final down = await _downloadCovers(userId, remoteCovers);
    await _removeUnusedCovers(userId, remoteCovers);

    await _state.setLastSyncedAt(clock.now());
    return SyncResult(
      pushed: pushed,
      pulled: pulled,
      coversUploaded: up,
      coversDownloaded: down,
      skipped: skipped,
    );
  }

  /// Whether any local row waits for upload (unowned rows are claimed by
  /// the next run).
  Future<bool> hasDirtyRows(String userId) async {
    for (final table in _db.syncedTables) {
      final row = await _db
          .customSelect(
            'SELECT 1 FROM "${table.actualTableName}" '
            'WHERE user_id IS NULL OR (is_dirty = 1 AND user_id = ?) LIMIT 1',
            variables: [Variable<String>(userId)],
            readsFrom: {table},
          )
          .getSingleOrNull();
      if (row != null) return true;
    }
    return false;
  }

  // Push ---------------------------------------------------------------------

  /// Sends the account's dirty rows (another account's rows wait for the
  /// user's decision, see `AppDatabase.foreignRowCount`).
  Future<int> _push(String userId) async {
    var pushed = 0;
    for (final table in _db.syncedTables) {
      final name = table.actualTableName;
      var afterRowId = 0;
      while (true) {
        final rows = await _db
            .customSelect(
              'SELECT rowid AS _rowid, * FROM "$name" '
              'WHERE is_dirty = 1 AND user_id = ? AND rowid > ? '
              'ORDER BY rowid LIMIT ?',
              variables: [
                Variable<String>(userId),
                Variable<int>(afterRowId),
                const Variable<int>(pushBatch),
              ],
              readsFrom: {table},
            )
            .get();
        if (rows.isEmpty) break;
        afterRowId = rows.last.read<int>('_rowid');

        await _remote.upsert(name, [
          for (final r in rows) toRemote(table, r.data),
        ]);
        // Clean only what was sent: a row edited meanwhile stays dirty.
        await _db.transaction(() async {
          for (final r in rows) {
            await _db.customUpdate(
              'UPDATE "$name" SET is_dirty = 0 '
              'WHERE id = ? AND updated_at = ?',
              variables: [
                Variable<String>(r.read<String>('id')),
                Variable<String>(r.read<String>('updated_at')),
              ],
              updates: {table},
            );
          }
        });
        pushed += rows.length;
        if (rows.length < pushBatch) break;
      }
    }
    return pushed;
  }

  /// Device row → cloud row: booleans become JSON booleans, device-only
  /// columns are dropped.
  @visibleForTesting
  static Map<String, Object?> toRemote(
    TableInfo<Table, Object?> table,
    Map<String, Object?> row,
  ) {
    final bools = {
      for (final c in table.$columns)
        if (c.type == DriftSqlType.bool) c.$name,
    };
    return {
      for (final c in table.$columns)
        if (c.$name != 'is_dirty')
          c.$name: bools.contains(c.$name) && row[c.$name] != null
              ? row[c.$name] == 1
              : row[c.$name],
    };
  }

  /// Cloud row → device row (clean): booleans as 0/1, timestamps in the
  /// device's UTC ISO format, unknown columns (`server_updated_at`) dropped.
  @visibleForTesting
  static Map<String, Object?> toLocal(
    TableInfo<Table, Object?> table,
    Map<String, Object?> row,
  ) {
    final local = <String, Object?>{};
    for (final c in table.$columns) {
      if (!row.containsKey(c.$name)) continue;
      final value = row[c.$name];
      local[c.$name] = switch (value) {
        null => null,
        final bool b => b ? 1 : 0,
        final String s when c.type == DriftSqlType.dateTime => DateTime.parse(
          s,
        ).toUtc().toIso8601String(),
        _ => value,
      };
    }
    local['is_dirty'] = 0;
    return local;
  }

  // Pull ---------------------------------------------------------------------

  Future<(int, int)> _pull() async {
    var pulled = 0;
    var skipped = 0;
    for (final table in _db.syncedTables) {
      final name = table.actualTableName;
      final saved = await _state.cursor(name);
      var after = saved == null
          ? null
          : SyncCursor(
              at: DateTime.parse(saved.at)
                  .subtract(pullOverlap)
                  .toUtc()
                  .toIso8601String(),
              id: '',
            );
      var newest = saved;

      while (true) {
        final rows = await _remote.changes(name, after: after, limit: pullPage);
        if (rows.isEmpty) break;
        await _db.transaction(() async {
          for (final row in rows) {
            try {
              final change = await _db.mergeRow(table, toLocal(table, row));
              if (change != RowChange.none) pulled++;
            } on Object catch (e) {
              // E.g. a constraint this device enforces; keep the rest.
              skipped++;
              debugPrint('Sync: skipped $name ${row['id']}: $e');
            }
          }
        });
        final last = rows.last;
        final cursor = SyncCursor(
          at: DateTime.parse(last['server_updated_at']! as String)
              .toUtc()
              .toIso8601String(),
          id: last['id']! as String,
        );
        if (newest == null ||
            DateTime.parse(cursor.at).isAfter(DateTime.parse(newest.at))) {
          newest = cursor;
          await _state.setCursor(name, cursor);
        }
        if (rows.length < pullPage) break;
        after = cursor;
      }
    }
    return (pulled, skipped);
  }

  // Covers -------------------------------------------------------------------

  /// Covers and note pictures any row uses (deleted rows too: undo brings
  /// them back).
  Future<Set<String>> _usedCovers() => _db.usedImageFiles();

  Future<int> _uploadCovers(String userId, Map<String, DateTime> remote) async {
    final local = await _covers.list();
    var uploaded = 0;
    for (final name in await _usedCovers()) {
      if (remote.containsKey(name) || !local.containsKey(name)) continue;
      final bytes = await _covers.read(name);
      if (bytes == null) continue;
      try {
        await _remote.uploadCover(userId, name, bytes);
        remote[name] = clock.now().toUtc();
        uploaded++;
      } on SyncException catch (e) {
        if (e.failure == SyncFailure.network) rethrow;
        // One bad file must not stop the sync (logged, retried next run).
        debugPrint('Sync: cover $name not uploaded: $e');
      }
    }
    return uploaded;
  }

  Future<int> _downloadCovers(
    String userId,
    Map<String, DateTime> remote,
  ) async {
    final local = await _covers.list();
    var downloaded = 0;
    for (final name in await _usedCovers()) {
      if (local.containsKey(name) || !remote.containsKey(name)) continue;
      final bytes = await _remote.downloadCover(userId, name);
      if (bytes == null) continue;
      await _covers.write(name, bytes);
      downloaded++;
    }
    return downloaded;
  }

  Future<void> _removeUnusedCovers(
    String userId,
    Map<String, DateTime> remote,
  ) async {
    final used = await _usedCovers();
    final before = clock.now().toUtc().subtract(orphanAge);
    bool unused(MapEntry<String, DateTime> e) =>
        !used.contains(e.key) && e.value.isBefore(before);

    for (final e in (await _covers.list()).entries.where(unused)) {
      await _covers.delete(e.key);
    }
    final remoteUnused = [for (final e in remote.entries.where(unused)) e.key];
    if (remoteUnused.isNotEmpty) {
      await _remote.deleteCovers(userId, remoteUnused);
    }
  }
}
