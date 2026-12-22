import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_layout.dart';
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
    ..where(
      (g) =>
          g.deletedAt.isNull() &
          g.isTemplate.equals(false) &
          _db.inActiveProject(g.projectId),
    )
    ..orderBy([
      (g) => OrderingTerm.desc(g.updatedAt),
      (g) => OrderingTerm.asc(g.id),
    ]);

  SimpleSelectStatement<$GridsTable, GridRow> _byId(String id) =>
      _db.select(_grids)..where(
        (g) =>
            g.id.equals(id) &
            g.deletedAt.isNull() &
            _db.inActiveProject(g.projectId),
      );

  @override
  Stream<List<Grid>> watchGrids() =>
      _alive().watch().map((rows) => rows.map(_toGrid).toList());

  @override
  Stream<List<Grid>> watchTemplates() =>
      (_db.select(_grids)
            ..where(
              (g) =>
                  g.deletedAt.isNull() &
                  g.isTemplate.equals(true) &
                  _db.inActiveProject(g.projectId),
            )
            ..orderBy([
              (g) => OrderingTerm.asc(g.name),
              (g) => OrderingTerm.asc(g.id),
            ]))
          .watch()
          .map((rows) => rows.map(_toGrid).toList());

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
    List<GridCellType> columnTypes = const [],
    List<({String label, GridCellColor color})> tags = const [],
    Map<(int, int), ({String text, String? tag})> cells = const {},
    GridStyle style = const GridStyle(),
  }) => _db.transaction(() async {
    final trimmed = _checkName(name);
    for (final (labels, what) in [(rows, 'rows'), (columns, 'columns')]) {
      if (labels.isEmpty || labels.length > GridLimits.maxLines) {
        throw ArgumentError.value(labels.length, what);
      }
    }
    final rowLines = [
      for (final l in rows) GridLine(id: newId(), label: l.trim()),
    ];
    final columnLines = [
      for (final (i, l) in columns.indexed)
        GridLine(
          id: newId(),
          label: l.trim(),
          type: i < columnTypes.length ? columnTypes[i] : GridCellType.text,
        ),
    ];
    final gridTags = [
      for (final t in tags.take(GridLimits.maxTags))
        GridTag(id: newId(), label: t.label.trim(), color: t.color),
    ];
    final now = nowUtc();
    final row = await _db
        .into(_grids)
        .insertReturning(
          GridsCompanion.insert(
            name: trimmed,
            kind: kind,
            rowLines: _encode(rowLines),
            columnLines: _encode(columnLines),
            tags: Value(_encodeTags(gridTags)),
            style: Value(_encodeStyle(style)),
            searchText: Value(SearchText.of([trimmed])),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    if (cells.isEmpty) return _toGrid(row);
    for (final MapEntry(key: (r, c), value: content) in cells.entries) {
      if (r < 0 || r >= rowLines.length || c < 0 || c >= columnLines.length) {
        continue;
      }
      String? tagId;
      for (final t in gridTags) {
        if (t.label == content.tag) tagId = t.id;
      }
      await _insertCell(
        row.id,
        GridCell(
          rowId: rowLines[r].id,
          columnId: columnLines[c].id,
          text: content.text.trim(),
          tagId: tagId,
        ),
        now,
      );
    }
    // Cell texts are searchable.
    await _touch(row.id, const GridsCompanion());
    return (await getGrid(row.id))!;
  });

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
        if (axis == GridAxis.column &&
            !lines[index].hidden &&
            grid.shownColumns.length == 1) {
          throw StateError('The last shown column stays');
        }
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
            (c.content.equals('').not() |
                c.color.isNotNull() |
                c.checked.isNotNull() |
                c.tagId.isNotNull() |
                c.emoji.isNotNull() |
                c.date.isNotNull() |
                c.note.isNotNull()),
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
  }) => _db.transaction(() async {
    final existing = await _cellRow(gridId, rowId, columnId);
    final base = existing == null || existing.deletedAt != null
        ? GridCell(rowId: rowId, columnId: columnId)
        : _toCell(existing);
    await saveCell(gridId, base.copyWith(text: text, color: color));
  });

  @override
  Future<void> saveCell(String gridId, GridCell cell) async {
    String? optional(String? value, int max, String name) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return null;
      if (trimmed.length > max) {
        throw ArgumentError.value(value, name, 'too long');
      }
      return trimmed;
    }

    final content = cell.text.trim();
    if (content.length > GridLimits.maxCellText) {
      throw ArgumentError.value(cell.text, 'text', 'too long');
    }
    final emoji = optional(cell.emoji, GridLimits.maxEmoji, 'emoji');
    final note = optional(cell.note, GridLimits.maxNote, 'note');
    final date = cell.date;
    if (date != null && !_isFloating(date)) {
      throw ArgumentError.value(date, 'date', 'not a floating date');
    }
    await _db.transaction(() async {
      final grid = await _require(gridId);
      if (!grid.rows.any((l) => l.id == cell.rowId)) {
        throw ArgumentError.value(cell.rowId, 'rowId');
      }
      if (!grid.columns.any((l) => l.id == cell.columnId)) {
        throw ArgumentError.value(cell.columnId, 'columnId');
      }
      final tagId = grid.tag(cell.tagId)?.id;
      final now = nowUtc();
      final existing = await _cellRow(gridId, cell.rowId, cell.columnId);
      final changes = GridCellsCompanion(
        content: Value(content),
        color: Value(cell.color),
        checked: Value(cell.checked),
        tagId: Value(tagId),
        emoji: Value(emoji),
        date: Value(date),
        note: Value(note),
      );
      final empty =
          content.isEmpty &&
          cell.color == null &&
          cell.checked == null &&
          tagId == null &&
          emoji == null &&
          date == null &&
          note == null;
      if (existing == null) {
        if (empty) return;
        await _db
            .into(_cells)
            .insert(
              changes.copyWith(
                gridId: Value(gridId),
                rowId: Value(cell.rowId),
                columnId: Value(cell.columnId),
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

  @override
  Future<bool> toggleCheck(String gridId, String rowId, String columnId) =>
      _db.transaction(() async {
        final existing = await _cellRow(gridId, rowId, columnId);
        final cell = existing == null || existing.deletedAt != null
            ? GridCell(rowId: rowId, columnId: columnId)
            : _toCell(existing);
        final checked = !(cell.checked ?? false);
        await saveCell(gridId, cell.copyWith(checked: checked));
        return checked;
      });

  @override
  Future<void> setColumnType(
    String gridId,
    String columnId,
    GridCellType type,
  ) => _db.transaction(() async {
    final grid = await _require(gridId);
    await _writeLines(gridId, GridAxis.column, [
      for (final l in grid.columns)
        if (l.id == columnId) l.copyWith(type: type) else l,
    ]);
  });

  @override
  Future<GridTag> saveTag(
    String gridId, {
    required String label,
    required GridCellColor color,
    String? id,
  }) {
    final trimmed = label.trim();
    if (trimmed.isEmpty || trimmed.length > GridLimits.maxTagLabel) {
      throw ArgumentError.value(label, 'label');
    }
    return _db.transaction(() async {
      final grid = await _require(gridId);
      final tags = [...grid.tags];
      final GridTag tag;
      if (id == null) {
        if (tags.length >= GridLimits.maxTags) {
          throw StateError('A table has at most ${GridLimits.maxTags} tags');
        }
        tag = GridTag(id: newId(), label: trimmed, color: color);
        tags.add(tag);
      } else {
        final index = tags.indexWhere((t) => t.id == id);
        if (index < 0) throw ArgumentError.value(id, 'id');
        tag = tags[index] = GridTag(id: id, label: trimmed, color: color);
      }
      await _touch(gridId, GridsCompanion(tags: Value(_encodeTags(tags))));
      return tag;
    });
  }

  @override
  Future<void> removeTag(String gridId, String tagId) =>
      _db.transaction(() async {
        final grid = await _require(gridId);
        await (_db.update(_cells)
              ..where((c) => c.gridId.equals(gridId) & c.tagId.equals(tagId)))
            .write(_changed(const GridCellsCompanion(tagId: Value(null))));
        await _touch(
          gridId,
          GridsCompanion(
            tags: Value(
              _encodeTags([
                for (final t in grid.tags)
                  if (t.id != tagId) t,
              ]),
            ),
          ),
        );
      });

  @override
  Future<void> updateLine(String gridId, GridAxis axis, GridLine line) =>
      _db.transaction(() async {
        final grid = await _require(gridId);
        final lines = grid.lines(axis);
        final index = lines.indexWhere((l) => l.id == line.id);
        if (index < 0) throw ArgumentError.value(line.id, 'line');
        final old = lines[index];
        final updated = line.copyWith(
          label: line.label.trim(),
          size: _clampSize(line.size),
          // Rows are never hidden.
          hidden: axis == GridAxis.column && line.hidden,
        );
        if (axis == GridAxis.column &&
            updated.hidden &&
            !old.hidden &&
            grid.shownColumns.length == 1) {
          throw StateError('One column stays shown');
        }
        var style = grid.style;
        if (updated.hidden && !old.hidden) {
          style = _without(
            grid,
            GridLayout.of(grid).mergesTouching(axis, old.id),
          );
        }
        await _touch(
          gridId,
          _linesCompanion(axis, [
            for (final l in lines)
              if (l.id == line.id) updated else l,
          ]).copyWith(style: Value(_encodeStyle(style))),
        );
      });

  @override
  Future<void> moveLine(
    String gridId,
    GridAxis axis,
    String lineId,
    int index,
  ) => _db.transaction(() async {
    final grid = await _require(gridId);
    final lines = [...grid.lines(axis)];
    final from = lines.indexWhere((l) => l.id == lineId);
    if (from < 0) throw ArgumentError.value(lineId, 'lineId');
    final to = index.clamp(0, lines.length - 1);
    if (from == to) return;
    final line = lines.removeAt(from);
    lines.insert(to, line);
    final moved = grid.copyWith(
      rows: axis == GridAxis.row ? lines : grid.rows,
      columns: axis == GridAxis.column ? lines : grid.columns,
    );
    // Blocks across the line, before or after the move, would change shape.
    final style = _without(grid, {
      ...GridLayout.of(grid).mergesTouching(axis, lineId),
      ...GridLayout.of(moved).mergesTouching(axis, lineId),
    });
    await _touch(
      gridId,
      _linesCompanion(axis, lines).copyWith(style: Value(_encodeStyle(style))),
    );
  });

  @override
  Future<GridLine> duplicateLine(
    String gridId,
    GridAxis axis,
    String lineId, {
    required String label,
  }) => _db.transaction(() async {
    final grid = await _require(gridId);
    final lines = [...grid.lines(axis)];
    final index = lines.indexWhere((l) => l.id == lineId);
    if (index < 0) throw ArgumentError.value(lineId, 'lineId');
    if (lines.length >= GridLimits.maxLines) {
      throw StateError('A table has at most ${GridLimits.maxLines} lines');
    }
    final copy = lines[index].copyWith(id: newId(), label: label.trim());
    lines.insert(index + 1, copy);
    final now = nowUtc();
    for (final cell in await getCells(gridId)) {
      final on = axis == GridAxis.row ? cell.rowId : cell.columnId;
      if (on != lineId) continue;
      await _insertCell(
        gridId,
        axis == GridAxis.row
            ? cell.copyWith(rowId: copy.id)
            : cell.copyWith(columnId: copy.id),
        now,
      );
    }
    await _writeLines(gridId, axis, lines);
    return copy;
  });

  @override
  Future<Grid> duplicateGrid(
    String gridId, {
    required String name,
    bool asTemplate = false,
    bool clearChecks = false,
  }) => _db.transaction(() async {
    final grid = await _require(gridId);
    final trimmed = _checkName(name);
    final now = nowUtc();
    // Same line ids: cells and merges refer to them, and ids only need
    // to be unique within a table.
    final row = await _db
        .into(_grids)
        .insertReturning(
          GridsCompanion.insert(
            name: trimmed,
            kind: grid.kind,
            rowLines: _encode(grid.rows),
            columnLines: _encode(grid.columns),
            tags: Value(_encodeTags(grid.tags)),
            style: Value(_encodeStyle(grid.style)),
            isTemplate: Value(asTemplate),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    for (final cell in await getCells(gridId)) {
      await _insertCell(
        row.id,
        clearChecks && cell.checked == true
            ? cell.copyWith(checked: false)
            : cell,
        now,
      );
    }
    await _touch(row.id, const GridsCompanion());
    return (await getGrid(row.id))!;
  });

  @override
  Future<void> setShowOnToday(String gridId, {required bool show}) =>
      _db.transaction(() async {
        final grid = await _require(gridId);
        final style = grid.style.copyWith(showOnToday: show);
        await _touch(gridId, GridsCompanion(style: Value(_encodeStyle(style))));
      });

  @override
  Future<void> setTheme(
    String gridId, {
    required GridTheme theme,
    GridCellColor? headerColor,
  }) => _db.transaction(() async {
    final grid = await _require(gridId);
    final style = grid.style.copyWith(theme: theme, headerColor: headerColor);
    await _touch(gridId, GridsCompanion(style: Value(_encodeStyle(style))));
  });

  @override
  Future<void> setMerge(
    String gridId,
    String rowId,
    String columnId, {
    required int rowSpan,
    required int columnSpan,
  }) => _db.transaction(() async {
    final grid = await _require(gridId);
    final others = [
      for (final m in grid.style.merges)
        if (m.rowId != rowId || m.columnId != columnId) m,
    ];
    final layout = GridLayout.of(
      grid.copyWith(style: grid.style.copyWith(merges: others)),
    );
    final r = layout.rows.indexWhere((l) => l.id == rowId);
    final c = layout.columns.indexWhere((l) => l.id == columnId);
    if (r < 0 || c < 0) throw ArgumentError.value('$rowId × $columnId');
    final single = rowSpan == 1 && columnSpan == 1;
    if (!single && !layout.canMerge(r, c, rowSpan, columnSpan)) {
      throw StateError('The block does not fit');
    }
    final style = grid.style.copyWith(
      merges: [
        ...others,
        if (!single)
          GridMerge(
            rowId: rowId,
            columnId: columnId,
            rowSpan: rowSpan,
            columnSpan: columnSpan,
          ),
      ],
    );
    await _touch(gridId, GridsCompanion(style: Value(_encodeStyle(style))));
  });

  /// [grid]'s style without [merges].
  static GridStyle _without(Grid grid, Iterable<GridMerge> merges) {
    final drop = merges.toSet();
    return grid.style.copyWith(
      merges: [
        for (final m in grid.style.merges)
          if (!drop.contains(m)) m,
      ],
    );
  }

  Future<void> _insertCell(String gridId, GridCell cell, DateTime now) => _db
      .into(_cells)
      .insert(
        GridCellsCompanion.insert(
          gridId: gridId,
          rowId: cell.rowId,
          columnId: cell.columnId,
          content: Value(cell.text),
          color: Value(cell.color),
          checked: Value(cell.checked),
          tagId: Value(cell.tagId),
          emoji: Value(cell.emoji),
          date: Value(cell.date),
          note: Value(cell.note),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );

  Future<GridCellRow?> _cellRow(String gridId, String rowId, String columnId) =>
      (_db.select(_cells)..where(
            (c) =>
                c.gridId.equals(gridId) &
                c.rowId.equals(rowId) &
                c.columnId.equals(columnId),
          ))
          .getSingleOrNull();

  Future<Grid> _require(String id) async {
    final grid = await getGrid(id);
    if (grid == null) throw ArgumentError.value(id, 'gridId', 'not found');
    return grid;
  }

  Future<void> _writeLines(String id, GridAxis axis, List<GridLine> lines) =>
      _touch(id, _linesCompanion(axis, lines));

  static GridsCompanion _linesCompanion(GridAxis axis, List<GridLine> lines) =>
      switch (axis) {
        GridAxis.row => GridsCompanion(rowLines: Value(_encode(lines))),
        GridAxis.column => GridsCompanion(columnLines: Value(_encode(lines))),
      };

  /// Applies [changes] and refreshes the search key (name + cell texts).
  Future<void> _touch(
    String id,
    GridsCompanion changes,
  ) => _db.transaction(() async {
    final update = _db.update(_grids)..where((g) => g.id.equals(id));
    await update.write(
      changes.copyWith(updatedAt: Value(nowUtc()), isDirty: const Value(true)),
    );
    final name =
        await (_db.selectOnly(_grids)
              ..addColumns([_grids.name])
              ..where(_grids.id.equals(id)))
            .map((r) => r.read(_grids.name))
            .getSingleOrNull();
    if (name == null) return;
    final tags =
        await (_db.selectOnly(_grids)
              ..addColumns([_grids.tags])
              ..where(_grids.id.equals(id)))
            .map((r) => r.read(_grids.tags))
            .getSingle();
    final texts =
        await (_db.selectOnly(_cells)
              ..addColumns([_cells.content, _cells.note])
              ..where(
                _cells.gridId.equals(id) &
                    _cells.deletedAt.isNull() &
                    (_cells.content.equals('').not() | _cells.note.isNotNull()),
              ))
            .map((r) => [r.read(_cells.content), r.read(_cells.note)])
            .get();
    await update.write(
      GridsCompanion(
        searchText: Value(
          SearchText.of([
            name,
            for (final t in _decodeTags(tags ?? '[]')) t.label,
            for (final pair in texts) ...pair,
          ]),
        ),
      ),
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

  static bool _isFloating(DateTime d) =>
      d.isUtc && d == DateTime.utc(d.year, d.month, d.day);

  static String _checkName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name', 'blank');
    return trimmed;
  }

  // Defaults are left out, so plain lines stay `{id, label}` as before.
  static String _encode(List<GridLine> lines) => jsonEncode([
    for (final l in lines)
      {
        'id': l.id,
        'label': l.label,
        if (l.type != GridCellType.text) 'type': l.type.name,
        if (l.size != 1) 'size': l.size,
        if (l.hidden) 'hidden': true,
        if (l.color case final color?) 'color': color.name,
        if (l.bold) 'bold': true,
        if (l.align != GridAlign.center) 'align': l.align.name,
        if (l.textSize != GridTextSize.normal) 'textSize': l.textSize.name,
      },
  ]);

  // Unknown values (from a newer app version) fall back to the defaults.
  static List<GridLine> _decode(String json) => List.unmodifiable([
    for (final l
        in (jsonDecode(json) as List<dynamic>).cast<Map<String, dynamic>>())
      GridLine(
        id: l['id'] as String,
        label: l['label'] as String,
        type: GridCellType.values.asNameMap()[l['type']] ?? GridCellType.text,
        size: _clampSize((l['size'] as num?)?.toDouble() ?? 1),
        hidden: l['hidden'] == true,
        color: GridCellColor.values.asNameMap()[l['color']],
        bold: l['bold'] == true,
        align: GridAlign.values.asNameMap()[l['align']] ?? GridAlign.center,
        textSize:
            GridTextSize.values.asNameMap()[l['textSize']] ??
            GridTextSize.normal,
      ),
  ]);

  static double _clampSize(double size) =>
      size.clamp(GridLimits.minSize, GridLimits.maxSize);

  static String _encodeStyle(GridStyle style) => jsonEncode({
    if (style.theme != GridTheme.plain) 'theme': style.theme.name,
    if (style.headerColor case final color?) 'headerColor': color.name,
    if (style.showOnToday) 'today': true,
    if (style.merges.isNotEmpty)
      'merges': [
        for (final m in style.merges)
          {
            'row': m.rowId,
            'column': m.columnId,
            'rowSpan': m.rowSpan,
            'columnSpan': m.columnSpan,
          },
      ],
  });

  static GridStyle _decodeStyle(String json) {
    final map = jsonDecode(json) as Map<String, dynamic>;
    return GridStyle(
      theme: GridTheme.values.asNameMap()[map['theme']] ?? GridTheme.plain,
      headerColor: GridCellColor.values.asNameMap()[map['headerColor']],
      showOnToday: map['today'] == true,
      merges: List.unmodifiable([
        for (final m
            in ((map['merges'] as List<dynamic>?) ?? const [])
                .cast<Map<String, dynamic>>())
          GridMerge(
            rowId: m['row'] as String,
            columnId: m['column'] as String,
            rowSpan: (m['rowSpan'] as num?)?.toInt() ?? 1,
            columnSpan: (m['columnSpan'] as num?)?.toInt() ?? 1,
          ),
      ]),
    );
  }

  static String _encodeTags(List<GridTag> tags) => jsonEncode([
    for (final t in tags) {'id': t.id, 'label': t.label, 'color': t.color.name},
  ]);

  static List<GridTag> _decodeTags(String json) => List.unmodifiable([
    for (final t
        in (jsonDecode(json) as List<dynamic>).cast<Map<String, dynamic>>())
      GridTag(
        id: t['id'] as String,
        label: t['label'] as String,
        color:
            GridCellColor.values.asNameMap()[t['color']] ?? GridCellColor.blue,
      ),
  ]);

  static Grid _toGrid(GridRow row) => Grid(
    id: row.id,
    name: row.name,
    kind: row.kind,
    rows: _decode(row.rowLines),
    columns: _decode(row.columnLines),
    tags: _decodeTags(row.tags),
    style: _decodeStyle(row.style),
    isTemplate: row.isTemplate,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static GridCell _toCell(GridCellRow row) => GridCell(
    rowId: row.rowId,
    columnId: row.columnId,
    text: row.content,
    color: row.color,
    checked: row.checked,
    tagId: row.tagId,
    emoji: row.emoji,
    date: row.date?.toUtc(),
    note: row.note,
  );
}
