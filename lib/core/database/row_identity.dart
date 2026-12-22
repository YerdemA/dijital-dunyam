import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/row_merge.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// New ids for rows whose id is taken by another account in the cloud (data
/// moved between accounts, a backup restored into another account).
extension RowIdentity on AppDatabase {
  /// Id of [id]'s copy in [userId]'s account. Always the same one, so two
  /// devices that moved the same data end up with one copy, not two.
  static String idInAccount(String userId, String id) =>
      const Uuid().v5(Namespace.url.value, 'sebbo:$userId/$id');

  /// Columns that hold another row's id.
  List<(TableInfo<Table, Object?>, String)> get _references => [
    (noteTags, 'note_id'),
    (noteTags, 'tag_id'),
    (collectionItems, 'collection_id'),
    (routineLogs, 'routine_id'),
    (gridCells, 'grid_id'),
    (reminders, 'source_id'),
  ];

  /// Gives the rows [ids] (table name → ids) their [idInAccount], follows
  /// every reference to them and marks what changed for upload.
  /// `updated_at` stays: this is not an edit. Where the copy is already here
  /// (synced from another device), the newer of the two is kept.
  Future<int> moveRowsToAccount(String userId, Map<String, Set<String>> ids) =>
      transaction(() async {
        // Parents and children change one after the other.
        await customStatement('PRAGMA defer_foreign_keys = ON');
        final renamed = {
          for (final set in ids.values)
            for (final id in set) id: idInAccount(userId, id),
        };
        final merged = <(TableInfo<Table, Object?>, String)>[];

        for (final table in syncedTables) {
          final name = table.actualTableName;
          final columns = [
            for (final (t, column) in _references)
              if (t == table) column,
          ];
          for (final id in ids[name] ?? const <String>{}) {
            final newId = renamed[id]!;
            final copy = await customSelect(
              'SELECT 1 FROM "$name" WHERE id = ?',
              variables: [Variable<String>(newId)],
            ).getSingleOrNull();
            if (copy == null) {
              await customUpdate(
                'UPDATE "$name" SET id = ?, is_dirty = 1 WHERE id = ?',
                variables: [Variable<String>(newId), Variable<String>(id)],
                updates: {table},
              );
              continue;
            }
            final row = await customSelect(
              'SELECT * FROM "$name" WHERE id = ?',
              variables: [Variable<String>(id)],
            ).getSingle();
            await mergeRow(table, {
              ...row.data,
              'id': newId,
              for (final c in columns) c: renamed[row.data[c]] ?? row.data[c],
            });
            merged.add((table, id));
          }
        }

        // Before the references move: the old rows would clash with their
        // copies on unique keys (one tag per note, one cell per position).
        for (final (table, id) in merged) {
          await customUpdate(
            'DELETE FROM "${table.actualTableName}" WHERE id = ?',
            variables: [Variable<String>(id)],
            updates: {table},
            updateKind: UpdateKind.delete,
          );
        }
        for (final (table, column) in _references) {
          for (final MapEntry(key: id, value: newId) in renamed.entries) {
            await customUpdate(
              'UPDATE OR IGNORE "${table.actualTableName}" '
              'SET "$column" = ?, is_dirty = 1 WHERE "$column" = ?',
              variables: [Variable<String>(newId), Variable<String>(id)],
              updates: {table},
            );
            // Ignored = the copy already has the same tag, cell or check.
            await customUpdate(
              'DELETE FROM "${table.actualTableName}" WHERE "$column" = ?',
              variables: [Variable<String>(id)],
              updates: {table},
              updateKind: UpdateKind.delete,
            );
          }
        }
        return renamed.length;
      });
}
