import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_repository.dart';
import 'package:drift/drift.dart';

/// [GridRepository] on Drift.
///
/// Lines live as JSON in the table row; a removed line's cells get
/// `deletedAt` (so an undo can bring them back), a cleared cell keeps its
/// row with empty content.
class DriftGridRepository implements GridRepository {
  const new(this._db);

  final AppDatabase _db;

  $GridsTable get _grids => _db.grids;
  $GridCellsTable get _cells => _db.gridCells;

  SimpleSelectStatement<$GridsTable, GridRow> _alive() => _db.select(_grids)
    ..where((g) => g.deletedAt.isNull())
    ..orderBy([
      (g) => OrderingTerm.desc(g.updatedAt),
      (g) => OrderingTerm.asc(g.id),
    ]);

  SimpleSelectStatement<$GridsTable, GridRow> _byId(String id) =>
      _db.select(_grids)..where((g) => g.id.equals(id) & g.deletedAt.isNull());

  @override
  Stream<List<Grid>> watchGrids() =>
      _alive().watch().map((rows) => rows.map(_toGrid).toList());

  @override
  Stream<List<Grid>> searchGrids(String query) {
    final where = searchFilter(_grids.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_alive()..where((_) => where)).watch().map(
      (rows) => rows.map(_toGrid).toList(),
    );
  }

  @override
  Future<List<Grid>> getGrids() async =>
      (await _alive().get()).map(_toGrid).toList();

  @override
  Stream<Grid?> watchGrid(String id) =>
      _byId(id).watchSingleOrNull().map((g) => g == null ? null : _toGrid(g));

  @override
  Future<Grid?> getGrid(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : _toGrid(row);
  }

  @override
  Future<Grid> createGrid({
    required String name,
    required GridKind kind,
    required List<String> rows,
    required List<String> columns,
  }) async {
    final trimmed = _checkName(name);
    for (final (labels, what) in [(rows, 'rows'), (columns, 'columns')]) {
      if (labels.isEmpty || labels.length > GridLimits.maxLines) {
        throw ArgumentError.value(labels.length, what);
      }
    }
    List<GridLine> lines(List<String> labels) => [
      for (final l in labels) GridLine(id: newId(), label: l.trim()),
    ];
    final now = nowUtc();
    final row = await _db
        .into(_grids)
        .insertReturning(
          GridsCompanion.insert(
            name: trimmed,
            kind: kind,
            rowLines: _encode(lines(rows)),
            columnLines: _encode(lines(columns)),
            searchText: Value(SearchText.of([trimmed])),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toGrid(row);
  }

  @override
  Future<void> renameGrid(String id, String name) async {
    final trimmed = _checkName(name);
    await _touch(id, GridsCompanion(name: Value(trimmed)));
  }

  @override
  Future<void> deleteGrid(String id) =>
      _touch(id, GridsCompanion(deletedAt: Value(nowUtc())));

  @override
  Future<void> restoreGrid(String id) =>
      _touch(id, const GridsCompanion(deletedAt: Value(null)));

  @override
  Future<GridLine> addLine(
    String gridId,
    GridAxis axis, {
    required String label,
    int? index,
  }) => _db.transaction(() async {
    final grid = await _require(gridId);
    final lines = [...grid.lines(axis)];
    if (lines.length >= GridLimits.maxLines) {
      throw StateError('A table has at most ${GridLimits.maxLines} lines');
    }
    final line = GridLine(id: newId(), label: label.trim());
    lines.insert((index ?? lines.length).clamp(0, lines.length), line);
    await _writeLines(gridId, axis, lines);
    return line;
  });

  @override
  Future<void> renameLine(
    String gridId,
    GridAxis axis,
    String lineId,
    String label,
  ) => _db.transaction(() async {
    final grid = await _require(gridId);
    await _writeLines(gridId, axis, [
      for (final l in grid.lines(axis))
        if (l.id == lineId) l.copyWith(label: label.trim()) else l,
    ]);
  });

  @override
  Future<int> removeLine(String gridId, GridAxis axis, String lineId) =>
      _db.transaction(() async {
        final grid = await _require(gridId);
        final lines = [...grid.lines(axis)];
        final index = lines.indexWhere((l) => l.id == lineId);
        if (index < 0) throw ArgumentError.value(lineId, 'lineId');
        if (lines.length == 1) throw StateError('The last line stays');
        lines.removeAt(index);
        await (_db.update(_cells)..where(
              (c) =>
                  c.gridId.equals(gridId) &
                  _onLine(c, axis, lineId) &
                  c.deletedAt.isNull(),
            ))
            .write(_changed(GridCellsCompanion(deletedAt: Value(nowUtc()))));
        // Last: also refreshes the search key without the removed cells.
        await _writeLines(gridId, axis, lines);
        return index;
      });

  @override
  Future<void> restoreLine(
    String gridId,
    GridAxis axis,
    GridLine line,
    int index,
  ) => _db.transaction(() async {
    final grid = await _require(gridId);
    final lines = [...grid.lines(axis)];
    if (lines.any((l) => l.id == line.id)) return;
    lines.insert(index.clamp(0, lines.length), line);
    await (_db.update(_cells)..where(
          (c) =>
              c.gridId.equals(gridId) &
              _onLine(c, axis, line.id) &
              c.deletedAt.isNotNull(),
        ))
        .write(_changed(const GridCellsCompanion(deletedAt: Value(null))));
    await _writeLines(gridId, axis, lines);
  });

  SimpleSelectStatement<$GridCellsTable, GridCellRow> _cellsOf(String id) =>
      _db.select(_cells)..where(
        (c) =>
            c.gridId.equals(id) &
            c.deletedAt.isNull() &
            (c.content.equals('').not() | c.color.isNotNull()),
      );

  @override
  Stream<List<GridCell>> watchCells(String gridId) =>
      _cellsOf(gridId).watch().map((rows) => rows.map(_toCell).toList());

  @override
  Future<List<GridCell>> getCells(String gridId) async =>
      (await _cellsOf(gridId).get()).map(_toCell).toList();

  @override
  Future<void> setCell(
    String gridId,
    String rowId,
    String columnId, {
    required String text,
    GridCellColor? color,
  }) async {
    final content = text.trim();
    if (content.length > GridLimits.maxCellText) {
      throw ArgumentError.value(text, 'text', 'too long');
    }
    await _db.transaction(() async {
      final grid = await _require(gridId);
      if (!grid.rows.any((l) => l.id == rowId)) {
        throw ArgumentError.value(rowId, 'rowId');
      }
      if (!grid.columns.any((l) => l.id == columnId)) {
        throw ArgumentError.value(columnId, 'columnId');
      }
      final now = nowUtc();
      final existing =
          await (_db.select(_cells)..where(
                (c) =>
                    c.gridId.equals(gridId) &
                    c.rowId.equals(rowId) &
                    c.columnId.equals(columnId),
              ))
              .getSingleOrNull();
      final changes = GridCellsCompanion(
        content: Value(content),
        color: Value(color),
      );
      if (existing == null) {
        if (content.isEmpty && color == null) return;
        await _db
            .into(_cells)
            .insert(
              changes.copyWith(
                gridId: Value(gridId),
                rowId: Value(rowId),
                columnId: Value(columnId),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      } else {
        await (_db.update(_cells)..where((c) => c.id.equals(existing.id)))
            .write(_changed(changes.copyWith(deletedAt: const Value(null))));
      }
      await _touch(gridId, const GridsCompanion());
    });
  }

  Future<Grid> _require(String id) async {
    final grid = await getGrid(id);
    if (grid == null) throw ArgumentError.value(id, 'gridId', 'not found');
    return grid;
  }

  Future<void> _writeLines(String id, GridAxis axis, List<GridLine> lines) =>
      _touch(id, switch (axis) {
        GridAxis.row => GridsCompanion(rowLines: Value(_encode(lines))),
        GridAxis.column => GridsCompanion(columnLines: Value(_encode(lines))),
      });

  /// Applies [changes] and refreshes the search key (name + cell texts).
  Future<void> _touch(String id, GridsCompanion changes) =>
      _db.transaction(() async {
        final update = _db.update(_grids)..where((g) => g.id.equals(id));
        await update.write(
          changes.copyWith(
            updatedAt: Value(nowUtc()),
            isDirty: const Value(true),
          ),
        );
        final name =
            await (_db.selectOnly(_grids)
                  ..addColumns([_grids.name])
                  ..where(_grids.id.equals(id)))
                .map((r) => r.read(_grids.name))
                .getSingleOrNull();
        if (name == null) return;
        final texts =
            await (_db.selectOnly(_cells)
                  ..addColumns([_cells.content])
                  ..where(
                    _cells.gridId.equals(id) &
                        _cells.deletedAt.isNull() &
                        _cells.content.equals('').not(),
                  ))
                .map((r) => r.read(_cells.content))
                .get();
        await update.write(
          GridsCompanion(searchText: Value(SearchText.of([name, ...texts]))),
        );
      });

  static GridCellsCompanion _changed(GridCellsCompanion changes) =>
      changes.copyWith(updatedAt: Value(nowUtc()), isDirty: const Value(true));

  static Expression<bool> _onLine(
    $GridCellsTable c,
    GridAxis axis,
    String lineId,
  ) => switch (axis) {
    GridAxis.row => c.rowId.equals(lineId),
    GridAxis.column => c.columnId.equals(lineId),
  };

  static String _checkName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name', 'blank');
    return trimmed;
  }

  static String _encode(List<GridLine> lines) => jsonEncode([
    for (final l in lines) {'id': l.id, 'label': l.label},
  ]);

  static List<GridLine> _decode(String json) => List.unmodifiable([
    for (final l
        in (jsonDecode(json) as List<dynamic>).cast<Map<String, dynamic>>())
      GridLine(id: l['id'] as String, label: l['label'] as String),
  ]);

  static Grid _toGrid(GridRow row) => Grid(
    id: row.id,
    name: row.name,
    kind: row.kind,
    rows: _decode(row.rowLines),
    columns: _decode(row.columnLines),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static GridCell _toCell(GridCellRow row) => GridCell(
    rowId: row.rowId,
    columnId: row.columnId,
    text: row.content,
    color: row.color,
  );
}
