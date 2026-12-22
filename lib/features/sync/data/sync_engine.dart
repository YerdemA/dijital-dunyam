import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/row_identity.dart';
import 'package:dijital_dunyam/core/database/row_merge.dart';
import 'package:dijital_dunyam/core/utils/image_refs.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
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
    final pushed = await _pushPersonal(userId);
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

  /// Synchronizes the rows of one shared project for a participant (e-mail
  /// account or anonymous). Personal rows are never touched by this path.
  ///
  /// Someone who may only read ([canEdit] `false`) gets the server's version
  /// back instead of uploading: the server refuses their edits, and one
  /// refused row would block the whole project.
  Future<SyncResult> syncProject(
    String projectId,
    String userId, {
    required bool canEdit,
  }) async {
    final version = await appVersion?.call();
    if (version != null) await _state.repullAfterUpdate(version);

    var up = 0;
    var pushed = 0;
    var discarded = false;
    if (canEdit) {
      up = await _uploadProjectImages(projectId, userId);
      for (final table in _db.syncedTables) {
        pushed += await _pushRows(
          table,
          'project_id = ?',
          projectId,
          // Rows made here have no owner yet; the server keeps the author of
          // existing ones.
          (row) => {...row, 'user_id': row['user_id'] ?? userId},
        );
      }
    } else {
      discarded = await _discardProjectEdits(projectId);
    }

    var pulled = 0;
    var skipped = 0;
    for (final table in _db.syncedTables) {
      final (p, s) = await _pullTable(
        table,
        cursorKey: '$projectId.${table.actualTableName}',
        projectId: projectId,
        fromStart: discarded,
      );
      pulled += p;
      skipped += s;
    }
    if (discarded) await _dropUnknownRows(projectId);
    final down = await _downloadProjectImages(projectId, userId);
    return SyncResult(
      pushed: pushed,
      pulled: pulled,
      coversUploaded: up,
      coversDownloaded: down,
      skipped: skipped,
    );
  }

  /// `updated_at` of a discarded edit: older than anything on the server, so
  /// the next pull replaces it.
  static const String _discardedAt = '1970-01-01T00:00:00.000Z';

  /// Marks a reader's local edits as outdated; whether there were any.
  Future<bool> _discardProjectEdits(String projectId) =>
      _db.transaction(() async {
        var changed = 0;
        for (final table in _db.syncedTables) {
          final name = table.actualTableName;
          changed += await _db.customUpdate(
            'UPDATE "$name" SET updated_at = ? '
            'WHERE project_id = ? AND is_dirty = 1',
            variables: [
              const Variable<String>(_discardedAt),
              Variable<String>(projectId),
            ],
            updates: {table},
          );
          // Second step: a changed `updated_at` marks the row dirty again.
          await _db.customUpdate(
            'UPDATE "$name" SET is_dirty = 0 '
            'WHERE project_id = ? AND updated_at = ?',
            variables: [
              Variable<String>(projectId),
              const Variable<String>(_discardedAt),
            ],
            updates: {table},
          );
        }
        return changed > 0;
      });

  /// Discarded rows the pull did not replace exist only here: a reader made
  /// them. Children go first.
  Future<void> _dropUnknownRows(String projectId) => _db.transaction(() async {
    for (final table in _db.syncedTables.reversed) {
      await _db.customUpdate(
        'DELETE FROM "${table.actualTableName}" '
        'WHERE project_id = ? AND updated_at = ?',
        variables: [
          Variable<String>(projectId),
          const Variable<String>(_discardedAt),
        ],
        updates: {table},
        updateKind: UpdateKind.delete,
      );
    }
  });

  /// Pictures of this user's records and edits their cloud folder lacks,
  /// before the rows that show them.
  Future<int> _uploadProjectImages(String projectId, String userId) async {
    final local = await _covers.list();
    final all = await _projectImages(projectId);
    final names = {
      for (final e in all.entries)
        if (e.value == null || e.value == userId) e.key,
      ...(await _projectImages(projectId, dirtyOnly: true)).keys,
    }.where(local.containsKey).toSet();
    if (names.isEmpty) return 0;
    final remote = await _remote.listCovers(userId);
    return await _uploadFiles(userId, names, local, remote);
  }

  /// Pictures live in the folder of whoever added them: usually the record's
  /// author, otherwise another participant.
  Future<int> _downloadProjectImages(String projectId, String userId) async {
    final local = await _covers.list();
    final missing = {
      for (final e in (await _projectImages(projectId)).entries)
        if (!local.containsKey(e.key)) e.key: e.value,
    };
    if (missing.isEmpty) return 0;
    final members = await _remote.projectMembers(projectId);
    var downloaded = 0;
    for (final MapEntry(key: name, value: author) in missing.entries) {
      for (final folder in {author ?? userId, ...members}) {
        final bytes = await _remote.downloadCover(folder, name);
        if (bytes == null) continue;
        await _covers.write(name, bytes);
        downloaded++;
        break;
      }
    }
    return downloaded;
  }

  /// Picture file → author of a (not deleted) project row that uses it.
  Future<Map<String, String?>> _projectImages(
    String projectId, {
    bool dirtyOnly = false,
  }) async {
    Future<List<QueryRow>> rows(
      TableInfo<Table, Object?> table,
      String column,
    ) => _db
        .customSelect(
          'SELECT user_id, "$column" AS content '
          'FROM "${table.actualTableName}" '
          'WHERE project_id = ? AND deleted_at IS NULL '
          'AND "$column" IS NOT NULL${dirtyOnly ? ' AND is_dirty = 1' : ''}',
          variables: [Variable<String>(projectId)],
          readsFrom: {table},
        )
        .get();
    String? author(QueryRow row) => row.read<String?>('user_id');
    String content(QueryRow row) => row.read<String>('content');
    return {
      for (final r in await rows(_db.collectionItems, 'cover_file'))
        content(r): author(r),
      for (final r in await rows(_db.notes, 'body'))
        for (final file in ImageRefs.inText(content(r))) file: author(r),
      for (final r in await rows(_db.diagrams, 'document'))
        for (final file in DiagramCodec.imageFiles(content(r))) file: author(r),
    };
  }

  /// Whether an edit in [projectId] waits for upload.
  Future<bool> hasDirtyProjectRows(String projectId) async {
    for (final table in _db.syncedTables) {
      final row = await _db
          .customSelect(
            'SELECT 1 FROM "${table.actualTableName}" '
            'WHERE project_id = ? AND is_dirty = 1 LIMIT 1',
            variables: [Variable<String>(projectId)],
            readsFrom: {table},
          )
          .getSingleOrNull();
      if (row != null) return true;
    }
    return false;
  }

  /// Whether any local row waits for upload (unowned rows are claimed by
  /// the next run).
  Future<bool> hasDirtyRows(String userId) async {
    for (final table in _db.syncedTables) {
      final row = await _db
          .customSelect(
            'SELECT 1 FROM "${table.actualTableName}" '
            'WHERE project_id IS NULL AND '
            '(user_id IS NULL OR (is_dirty = 1 AND user_id = ?)) LIMIT 1',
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
      pushed += await _pushRows(
        table,
        'project_id IS NULL AND user_id = ?',
        userId,
        (row) => row,
      );
    }
    return pushed;
  }

  /// [_push]; when the cloud refuses, rows whose id belongs to another
  /// account get a new one and the push is tried once more. Such rows come
  /// from data moved between accounts or a restored backup: without this,
  /// they would block the account's sync for good.
  Future<int> _pushPersonal(String userId) async {
    try {
      return await _push(userId);
    } on SyncException catch (e) {
      if (e.failure != SyncFailure.auth) rethrow;
      final refused = await _rowsNotInAccount(userId);
      if (refused.isEmpty) rethrow;
      final moved = await _db.moveRowsToAccount(userId, refused);
      debugPrint('Sync: $moved rows got new ids in this account.');
      return await _push(userId);
    }
  }

  /// Ids waiting for upload that the account does not have in the cloud,
  /// by table: new rows, and rows another account holds.
  Future<Map<String, Set<String>>> _rowsNotInAccount(String userId) async {
    final result = <String, Set<String>>{};
    for (final table in _db.syncedTables) {
      final name = table.actualTableName;
      final rows = await _db
          .customSelect(
            'SELECT id FROM "$name" '
            'WHERE project_id IS NULL AND user_id = ? AND is_dirty = 1',
            variables: [Variable<String>(userId)],
            readsFrom: {table},
          )
          .get();
      final ids = {for (final r in rows) r.read<String>('id')};
      if (ids.isEmpty) continue;
      ids.removeAll(await _remote.ownIds(userId, name, ids));
      if (ids.isNotEmpty) result[name] = ids;
    }
    return result;
  }

  /// Uploads the dirty rows of [table] that match [where] (one `?`:
  /// [argument]); [prepare] completes each cloud row.
  Future<int> _pushRows(
    TableInfo<Table, Object?> table,
    String where,
    String argument,
    Map<String, Object?> Function(Map<String, Object?> row) prepare,
  ) async {
    final name = table.actualTableName;
    var pushed = 0;
    var afterRowId = 0;
    while (true) {
      final rows = await _db
          .customSelect(
            'SELECT rowid AS _rowid, * FROM "$name" '
            'WHERE $where AND is_dirty = 1 AND rowid > ? '
            'ORDER BY rowid LIMIT ?',
            variables: [
              Variable<String>(argument),
              Variable<int>(afterRowId),
              const Variable<int>(pushBatch),
            ],
            readsFrom: {table},
          )
          .get();
      if (rows.isEmpty) break;
      afterRowId = rows.last.read<int>('_rowid');

      await _remote.upsert(name, [
        for (final r in rows) prepare(toRemote(table, r.data)),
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
      final (p, s) = await _pullTable(table, cursorKey: table.actualTableName);
      pulled += p;
      skipped += s;
    }
    return (pulled, skipped);
  }

  /// Merges the cloud changes of [table] since its cursor ([fromStart]: all
  /// of them): one project's rows, or the personal ones. Returns how many
  /// rows changed and how many had to be skipped.
  Future<(int, int)> _pullTable(
    TableInfo<Table, Object?> table, {
    required String cursorKey,
    String? projectId,
    bool fromStart = false,
  }) async {
    final name = table.actualTableName;
    var pulled = 0;
    var skipped = 0;
    final saved = fromStart ? null : await _state.cursor(cursorKey);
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
      final rows = await _remote.changes(
        name,
        after: after,
        limit: pullPage,
        projectId: projectId,
      );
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
        await _state.setCursor(cursorKey, cursor);
      }
      if (rows.length < pullPage) break;
      after = cursor;
    }
    return (pulled, skipped);
  }

  // Covers -------------------------------------------------------------------

  /// Covers and note pictures any row uses (deleted rows too: undo brings
  /// them back).
  Future<Set<String>> _usedCovers() => _db.usedImageFiles();

  Future<int> _uploadCovers(String userId, Map<String, DateTime> remote) async {
    final local = await _covers.list();
    return await _uploadFiles(userId, await _usedCovers(), local, remote);
  }

  /// Uploads those [names] the device has and [remote] lacks (added there).
  Future<int> _uploadFiles(
    String userId,
    Set<String> names,
    Map<String, DateTime> local,
    Map<String, DateTime> remote,
  ) async {
    var uploaded = 0;
    for (final name in names) {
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
