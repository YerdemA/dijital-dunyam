import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/row_merge.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/backup/domain/backup.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:drift/drift.dart';

/// [BackupRepository] that copies raw rows, so every column (enums, JSON
/// text, ISO dates) round-trips exactly as stored.
class DriftBackupRepository implements BackupRepository {
  new(this._db, this._covers);

  final AppDatabase _db;
  final CoverStore _covers;

  /// File marker, so an unrelated JSON file is rejected.
  static const String format = 'dijital-dunyam-backup';

  /// Version of the file layout (not the database schema).
  static const int version = 1;

  static final RegExp _coverName = RegExp(r'^[A-Za-z0-9_-]+\.[A-Za-z0-9]+$');

  /// Syncable tables in foreign-key order (parents first).
  List<TableInfo<Table, Object?>> get tables => _db.syncedTables;

  /// Tables whose live rows are counted as "items" in the summary.
  List<TableInfo<Table, Object?>> get _itemTables => [
    _db.notes,
    _db.collectionItems,
    _db.events,
    _db.people,
    _db.routines,
    _db.grids,
    _db.tasks,
    _db.diagrams,
  ];

  @override
  Future<Uint8List> export() async {
    final data = <String, List<Map<String, Object?>>>{};
    for (final table in tables) {
      final rows = await _db
          .customSelect(
            // Shared projects live in the cloud; a backup is personal.
            'SELECT * FROM "${table.actualTableName}" '
            'WHERE project_id IS NULL',
            readsFrom: {table},
          )
          .get();
      data[table.actualTableName] = [for (final r in rows) r.data];
    }

    // List covers and note pictures of rows that are not deleted.
    final covers = <String, String>{};
    for (final name in await _db.usedImageFiles(includeDeleted: false)) {
      final bytes = await _covers.read(name);
      if (bytes != null) covers[name] = base64Encode(bytes);
    }

    final json = <String, Object?>{
      'format': format,
      'version': version,
      'schemaVersion': _db.schemaVersion,
      'exportedAt': nowUtc().toIso8601String(),
      'tables': data,
      'covers': covers,
    };
    return utf8.encode(jsonEncode(json));
  }

  @override
  BackupFile read(Uint8List bytes) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on FormatException catch (e) {
      throw BackupFormatException(BackupError.invalid, e.message);
    }
    if (decoded is! Map<String, Object?> || decoded['format'] != format) {
      throw const BackupFormatException(BackupError.invalid, 'not a backup');
    }
    final fileVersion = decoded['version'];
    final schema = decoded['schemaVersion'];
    if (fileVersion is! int || schema is! int) {
      throw const BackupFormatException(BackupError.invalid, 'no version');
    }
    if (fileVersion > version || schema > _db.schemaVersion) {
      throw BackupFormatException(
        BackupError.newerVersion,
        'file v$fileVersion / schema $schema',
      );
    }
    final exportedAt = DateTime.tryParse('${decoded['exportedAt']}');
    final tableData = decoded['tables'];
    final covers = decoded['covers'] ?? const <String, Object?>{};
    if (exportedAt == null ||
        tableData is! Map<String, Object?> ||
        covers is! Map<String, Object?>) {
      throw const BackupFormatException(BackupError.invalid, 'bad header');
    }

    var items = 0;
    for (final table in tables) {
      final rows = tableData[table.actualTableName] ?? const <Object?>[];
      if (rows is! List<Object?>) {
        throw BackupFormatException(
          BackupError.invalid,
          '${table.actualTableName} is not a list',
        );
      }
      for (final row in rows) {
        _checkRow(table, row);
      }
      if (_itemTables.contains(table)) {
        items += rows
            .whereType<Map<String, Object?>>()
            .where((r) => r['deleted_at'] == null)
            .length;
      }
    }

    return BackupFile(
      exportedAt: exportedAt.toUtc(),
      itemCount: items,
      coverCount: covers.length,
      data: decoded,
    );
  }

  /// A row must be an object with an id, a parsable `updated_at` and only
  /// plain JSON values.
  void _checkRow(TableInfo<Table, Object?> table, Object? row) {
    String bad(String why) => '${table.actualTableName}: $why';
    if (row is! Map<String, Object?>) {
      throw BackupFormatException(BackupError.invalid, bad('row not object'));
    }
    if (row['id'] is! String) {
      throw BackupFormatException(BackupError.invalid, bad('no id'));
    }
    if (DateTime.tryParse('${row['updated_at']}') == null) {
      throw BackupFormatException(BackupError.invalid, bad('no updated_at'));
    }
    for (final value in row.values) {
      if (value != null && value is! String && value is! num) {
        throw BackupFormatException(BackupError.invalid, bad('bad value'));
      }
    }
  }

  @override
  Future<RestoreResult> restore(BackupFile backup) async {
    final tableData = backup.data['tables']! as Map<String, Object?>;
    var added = 0;
    var updated = 0;

    await _db.transaction(() async {
      for (final table in tables) {
        final rows = tableData[table.actualTableName];
        if (rows is! List<Object?>) continue;
        for (final raw in rows.cast<Map<String, Object?>>()) {
          final change = await _db.mergeRow(table, {
            ...raw,
            // Not pushed from this device yet; the account claims it.
            'is_dirty': 1,
            'user_id': null,
          });
          if (change == RowChange.added) added++;
          if (change == RowChange.updated) updated++;
        }
      }
    });

    var covers = 0;
    final coverData = backup.data['covers'];
    if (coverData is Map<String, Object?>) {
      for (final MapEntry(:key, :value) in coverData.entries) {
        if (!_coverName.hasMatch(key) || value is! String) continue;
        if (await _covers.read(key) != null) continue;
        final Uint8List bytes;
        try {
          bytes = base64Decode(value);
        } on FormatException {
          continue;
        }
        await _covers.write(key, bytes);
        covers++;
      }
    }
    return RestoreResult(added: added, updated: updated, covers: covers);
  }
}
