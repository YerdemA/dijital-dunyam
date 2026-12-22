import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:drift/drift.dart';

/// What [RowMerge.mergeRow] did with a row.
enum RowChange { none, added, updated }

/// Last-writer-wins merge of raw rows (backups, cloud sync).
extension RowMerge on AppDatabase {
  /// Merges [row] — SQL values by column name, at least `id` and
  /// `updated_at` — into [table]:
  /// * a new id is inserted (a row with another id holding the same unique
  ///   key, e.g. the same routine check from two devices, is skipped);
  /// * an existing row is overwritten only when [row]'s `updated_at` is
  ///   newer;
  /// * columns this schema does not know are dropped;
  /// * values of columns with a type converter (enums, JSON lists) must
  ///   read back, otherwise [FormatException] is thrown and nothing is
  ///   written: a value from a newer app version must not break reading
  ///   the whole table here.
  ///
  /// `is_dirty` is taken from [row]. Writing a newer `updated_at` fires the
  /// mark-dirty trigger, so a clean row (`is_dirty = 0`) is cleared again
  /// afterwards. Run inside a transaction when merging many rows.
  Future<RowChange> mergeRow(
    TableInfo<Table, Object?> table,
    Map<String, Object?> row,
  ) async {
    final name = table.actualTableName;
    final known = {for (final c in table.$columns) c.$name};
    final values = {
      for (final e in row.entries)
        if (known.contains(e.key)) e.key: e.value,
    };
    final id = values['id']! as String;
    for (final c in table.$columns) {
      final value = values[c.$name];
      if (value == null || c is! GeneratedColumnWithTypeConverter) continue;
      try {
        (c.converter as TypeConverter<Object?, Object?>).fromSql(value);
      } on Object catch (e) {
        throw FormatException('$name.${c.$name}: $e');
      }
    }
    final local = await customSelect(
      'SELECT updated_at FROM "$name" WHERE id = ?',
      variables: [Variable<String>(id)],
      readsFrom: {table},
    ).getSingleOrNull();

    final columns = values.keys.toList();
    final variables = [for (final c in columns) Variable<Object>(values[c])];

    if (local == null) {
      // DO NOTHING only for uniqueness conflicts; other constraint failures
      // (CHECK, NOT NULL, foreign keys) throw.
      final changed = await customUpdate(
        'INSERT INTO "$name" '
        '(${columns.map((c) => '"$c"').join(', ')}) '
        'VALUES (${List.filled(columns.length, '?').join(', ')}) '
        'ON CONFLICT DO NOTHING',
        variables: variables,
        updates: {table},
        updateKind: UpdateKind.insert,
      );
      if (changed > 0) {
        // The `*_project_scope` triggers put new rows into the open project;
        // a merged row belongs where it says (personal when it says nothing).
        await customUpdate(
          'UPDATE "$name" SET project_id = ? WHERE id = ?',
          variables: [
            Variable<String>(values['project_id'] as String?),
            Variable<String>(id),
          ],
          updates: {table},
        );
      }
      return changed > 0 ? RowChange.added : RowChange.none;
    }

    final localAt = DateTime.parse(local.read<String>('updated_at'));
    final rowAt = DateTime.parse(values['updated_at']! as String);
    if (!rowAt.isAfter(localAt)) return RowChange.none;

    final changed = await customUpdate(
      'UPDATE "$name" SET '
      '${columns.map((c) => '"$c" = ?').join(', ')} WHERE id = ?',
      variables: [...variables, Variable<String>(id)],
      updates: {table},
    );
    if (changed == 0) return RowChange.none;
    if (values['is_dirty'] == 0) {
      // Leaves `updated_at` alone, so the trigger does not fire again.
      await customUpdate(
        'UPDATE "$name" SET is_dirty = 0 WHERE id = ?',
        variables: [Variable<String>(id)],
        updates: {table},
      );
    }
    return RowChange.updated;
  }
}
