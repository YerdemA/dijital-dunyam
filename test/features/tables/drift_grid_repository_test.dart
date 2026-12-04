import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/tables/data/drift_grid_repository.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftGridRepository repo;
  final t0 = DateTime.utc(2026, 12, 3, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftGridRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(Future<T> Function() body, [DateTime? time]) =>
      withClock(Clock.fixed(time ?? t0), body);

  Future<Grid> timetable() => at(
    () => repo.createGrid(
      name: ' Ders programı ',
      kind: GridKind.lessons,
      rows: ['1. ders', '2. ders'],
      columns: ['Pzt', 'Sal', 'Çar'],
    ),
  );

  List<String> labels(List<GridLine> lines) => [for (final l in lines) l.label];

  test('create: lines with distinct ids round-trip', () async {
    final g = await timetable();
    expect(g.name, 'Ders programı');
    expect(g.kind, GridKind.lessons);
    expect(labels(g.rows), ['1. ders', '2. ders']);
    expect(labels(g.columns), ['Pzt', 'Sal', 'Çar']);
    final ids = {...g.rows.map((l) => l.id), ...g.columns.map((l) => l.id)};
    expect(ids, hasLength(5));
    expect((g.createdAt, g.updatedAt), (t0, t0));
    expect(await repo.getGrid(g.id), g);
    expect(await repo.getGrids(), [g]);
  });

  test('create: invalid input is rejected', () async {
    Future<Grid> create({
      String name = 'T',
      List<String> rows = const ['1'],
      List<String> columns = const ['A'],
    }) => repo.createGrid(
      name: name,
      kind: GridKind.blank,
      rows: rows,
      columns: columns,
    );
    await expectLater(create(name: '  '), throwsArgumentError);
    await expectLater(create(rows: []), throwsArgumentError);
    await expectLater(create(columns: []), throwsArgumentError);
    await expectLater(
      create(columns: List.filled(GridLimits.maxLines + 1, 'x')),
      throwsArgumentError,
    );
    expect(await repo.getGrids(), isEmpty);
  });

  test('rename, delete and restore; newest change first', () async {
    final a = await timetable();
    final b = await at(
      () => repo.createGrid(
        name: 'Spor',
        kind: GridKind.sport,
        rows: ['1'],
        columns: ['Pzt'],
      ),
      t0.add(const Duration(minutes: 1)),
    );
    expect((await repo.getGrids()).map((g) => g.id), [b.id, a.id]);

    await at(
      () => repo.renameGrid(a.id, ' 9-A '),
      t0.add(const Duration(minutes: 2)),
    );
    expect((await repo.getGrids()).map((g) => g.name), ['9-A', 'Spor']);
    await expectLater(repo.renameGrid(a.id, ''), throwsArgumentError);

    await repo.deleteGrid(a.id);
    expect(await repo.getGrid(a.id), isNull);
    expect((await repo.getGrids()).map((g) => g.id), [b.id]);
    await repo.restoreGrid(a.id);
    expect((await repo.getGrid(a.id))?.name, '9-A');
  });

  test('cells: set, recolor, clear; only non-empty ones are listed', () async {
    final g = await timetable();
    final r1 = g.rows[0].id;
    final c2 = g.columns[1].id;
    await at(
      () => repo.setCell(g.id, r1, c2, text: ' Matematik '),
      t0.add(const Duration(hours: 1)),
    );
    expect(await repo.getCells(g.id), [
      GridCell(rowId: r1, columnId: c2, text: 'Matematik'),
    ]);
    expect(
      (await repo.getGrid(g.id))!.updatedAt,
      t0.add(const Duration(hours: 1)),
    );

    await repo.setCell(
      g.id,
      r1,
      c2,
      text: 'Matematik',
      color: GridCellColor.blue,
    );
    expect((await repo.getCells(g.id)).single.color, GridCellColor.blue);

    // A colored cell without text still counts.
    await repo.setCell(g.id, r1, c2, text: '', color: GridCellColor.blue);
    expect((await repo.getCells(g.id)).single.text, '');

    await repo.setCell(g.id, r1, c2, text: '  ');
    expect(await repo.getCells(g.id), isEmpty);
    expect(await db.select(db.gridCells).get(), hasLength(1), reason: 'reused');

    // Clearing a cell that never existed writes nothing.
    await repo.setCell(g.id, g.rows[1].id, c2, text: '');
    expect(await db.select(db.gridCells).get(), hasLength(1));
  });

  test('cells: unknown lines and over-long text are rejected', () async {
    final g = await timetable();
    final r = g.rows.first.id;
    final c = g.columns.first.id;
    await expectLater(
      repo.setCell(g.id, 'nope', c, text: 'x'),
      throwsArgumentError,
    );
    await expectLater(
      repo.setCell(g.id, r, 'nope', text: 'x'),
      throwsArgumentError,
    );
    await expectLater(
      repo.setCell(g.id, r, c, text: 'x' * (GridLimits.maxCellText + 1)),
      throwsArgumentError,
    );
    await expectLater(
      repo.setCell('missing', r, c, text: 'x'),
      throwsArgumentError,
    );
  });

  test('lines: add at an index or the end, rename', () async {
    final g = await timetable();
    final first = await repo.addLine(
      g.id,
      GridAxis.column,
      label: ' Paz ',
      index: 0,
    );
    final last = await repo.addLine(g.id, GridAxis.row, label: '3. ders');
    var now = (await repo.getGrid(g.id))!;
    expect(labels(now.columns), ['Paz', 'Pzt', 'Sal', 'Çar']);
    expect(now.columns.first, first);
    expect(labels(now.rows), ['1. ders', '2. ders', '3. ders']);
    expect(now.rows.last, last);

    await repo.renameLine(g.id, GridAxis.row, last.id, ' Etüt ');
    now = (await repo.getGrid(g.id))!;
    expect(labels(now.rows), ['1. ders', '2. ders', 'Etüt']);
    expect(now.rows.last.id, last.id);
  });

  test('lines: at most the limit', () async {
    final g = await repo.createGrid(
      name: 'Büyük',
      kind: GridKind.blank,
      rows: ['1'],
      columns: List.filled(GridLimits.maxLines, 'x'),
    );
    await expectLater(
      repo.addLine(g.id, GridAxis.column, label: 'y'),
      throwsStateError,
    );
    await repo.addLine(g.id, GridAxis.row, label: '2');
  });

  test('lines: remove hides the cells; restore brings both back', () async {
    final g = await timetable();
    final sal = g.columns[1];
    await repo.setCell(g.id, g.rows[0].id, sal.id, text: 'Fizik');
    await repo.setCell(g.id, g.rows[1].id, sal.id, text: 'Kimya');
    await repo.setCell(g.id, g.rows[0].id, g.columns[0].id, text: 'Tarih');

    final index = await repo.removeLine(g.id, GridAxis.column, sal.id);
    expect(index, 1);
    expect(labels((await repo.getGrid(g.id))!.columns), ['Pzt', 'Çar']);
    expect((await repo.getCells(g.id)).map((c) => c.text), ['Tarih']);

    await repo.restoreLine(g.id, GridAxis.column, sal, index);
    expect(labels((await repo.getGrid(g.id))!.columns), ['Pzt', 'Sal', 'Çar']);
    expect(
      (await repo.getCells(g.id)).map((c) => c.text),
      unorderedEquals(['Fizik', 'Kimya', 'Tarih']),
    );

    // Restoring twice does not duplicate the line.
    await repo.restoreLine(g.id, GridAxis.column, sal, index);
    expect((await repo.getGrid(g.id))!.columns, hasLength(3));
  });

  test('lines: the last one stays', () async {
    final g = await repo.createGrid(
      name: 'Tek',
      kind: GridKind.blank,
      rows: ['1'],
      columns: ['A', 'B'],
    );
    await expectLater(
      repo.removeLine(g.id, GridAxis.row, g.rows.single.id),
      throwsStateError,
    );
    await expectLater(
      repo.removeLine(g.id, GridAxis.row, 'nope'),
      throwsArgumentError,
    );
  });

  test('watch: grids and cells follow changes', () async {
    final g = await timetable();
    final grids = repo.watchGrid(g.id);
    final cells = repo.watchCells(g.id);
    final r = g.rows.first.id;
    final c = g.columns.first.id;

    final gridSeen = expectLater(
      grids.map((g) => g == null ? null : labels(g.rows)),
      emitsInOrder([
        ['1. ders', '2. ders'],
        ['1. ders', '2. ders', '3. ders'],
      ]),
    );
    final cellSeen = expectLater(
      cells.map((l) => l.map((c) => c.text).toList()),
      emitsInOrder([
        isEmpty,
        ['Müzik'],
      ]),
    );
    await pumpEventQueue();
    await repo.addLine(g.id, GridAxis.row, label: '3. ders');
    await repo.setCell(g.id, r, c, text: 'Müzik');
    await gridSeen;
    await cellSeen;
  });

  group('rich cells (10.1)', () {
    test('saveCell keeps every field; setCell keeps the others', () async {
      final g = await timetable();
      final r = g.rows.first.id;
      final c = g.columns.first.id;
      await repo.saveCell(
        g.id,
        GridCell(
          rowId: r,
          columnId: c,
          text: ' Matematik ',
          emoji: ' 📐 ',
          date: DateTime.utc(2026, 12, 10),
          note: ' Ödev: s. 42 ',
          checked: false,
        ),
      );
      await repo.setCell(
        g.id,
        r,
        c,
        text: 'Geometri',
        color: GridCellColor.blue,
      );
      final cell = (await repo.getCells(g.id)).single;
      expect(cell.text, 'Geometri');
      expect(cell.color, GridCellColor.blue);
      expect(cell.emoji, '📐');
      expect(cell.date, DateTime.utc(2026, 12, 10));
      expect(cell.note, 'Ödev: s. 42');
      expect(cell.checked, isFalse);
    });

    test('a cell with only a tick box, date or note is not empty', () async {
      final g = await timetable();
      final [c1, c2, c3] = g.columns;
      final r = g.rows.first.id;
      await repo.saveCell(
        g.id,
        GridCell(rowId: r, columnId: c1.id, checked: false),
      );
      await repo.saveCell(
        g.id,
        GridCell(rowId: r, columnId: c2.id, date: DateTime.utc(2026, 12, 10)),
      );
      await repo.saveCell(g.id, GridCell(rowId: r, columnId: c3.id, note: 'x'));
      expect(await repo.getCells(g.id), hasLength(3));
      // Blank texts count as nothing.
      await repo.saveCell(
        g.id,
        GridCell(rowId: r, columnId: c3.id, note: '  ', emoji: ' '),
      );
      expect(await repo.getCells(g.id), hasLength(2));
    });

    test('checks', () async {
      final g = await timetable();
      final r = g.rows.first.id;
      final c = g.columns.first.id;
      await expectLater(
        () => repo.saveCell(
          g.id,
          GridCell(rowId: r, columnId: c, date: DateTime.utc(2026, 12, 10, 9)),
        ),
        throwsArgumentError,
      );
      await expectLater(
        () => repo.saveCell(
          g.id,
          GridCell(rowId: r, columnId: c, note: 'x' * (GridLimits.maxNote + 1)),
        ),
        throwsArgumentError,
      );
      await expectLater(
        () => repo.saveCell(g.id, GridCell(rowId: 'nope', columnId: c)),
        throwsArgumentError,
      );
    });

    test('toggleCheck ticks, unticks and keeps the text', () async {
      final g = await timetable();
      final r = g.rows.first.id;
      final c = g.columns.first.id;
      await repo.setCell(g.id, r, c, text: 'Bulaşık');
      expect(await repo.toggleCheck(g.id, r, c), isTrue);
      expect((await repo.getCells(g.id)).single.checked, isTrue);
      expect(await repo.toggleCheck(g.id, r, c), isFalse);
      final cell = (await repo.getCells(g.id)).single;
      expect(cell.checked, isFalse);
      expect(cell.text, 'Bulaşık');
      // An empty cell can be ticked too.
      expect(await repo.toggleCheck(g.id, g.rows.last.id, c), isTrue);
    });

    test('column types are stored with the lines; rows stay text', () async {
      final g = await timetable();
      final c = g.columns[1].id;
      await repo.setColumnType(g.id, c, GridCellType.checkbox);
      await repo.renameLine(g.id, GridAxis.column, c, 'Salı');
      final after = (await repo.getGrid(g.id))!;
      expect(after.typeOf(c), GridCellType.checkbox);
      expect(after.columns[1].label, 'Salı');
      expect(after.typeOf(g.columns.first.id), GridCellType.text);
      final raw = await db.select(db.grids).getSingle();
      expect(raw.rowLines, isNot(contains('type')));
    });

    test('tags: add, rename, remove (taken off the cells), search', () async {
      final g = await timetable();
      final r = g.rows.first.id;
      final c = g.columns.first.id;
      final math = await repo.saveTag(
        g.id,
        label: ' Matematik ',
        color: GridCellColor.blue,
      );
      expect(math.label, 'Matematik');
      await repo.saveCell(
        g.id,
        GridCell(rowId: r, columnId: c, tagId: math.id),
      );
      // Unknown tags are not stored.
      await repo.saveCell(
        g.id,
        GridCell(rowId: g.rows.last.id, columnId: c, tagId: 'gone'),
      );
      expect(await repo.getCells(g.id), hasLength(1));

      await repo.saveTag(
        g.id,
        id: math.id,
        label: 'Geometri',
        color: GridCellColor.green,
      );
      var grid = (await repo.getGrid(g.id))!;
      expect(grid.tags.single.label, 'Geometri');
      expect(grid.tag(math.id)?.color, GridCellColor.green);
      expect(await repo.searchGrids('geometri').first, hasLength(1));

      await repo.removeTag(g.id, math.id);
      grid = (await repo.getGrid(g.id))!;
      expect(grid.tags, isEmpty);
      expect(await repo.getCells(g.id), isEmpty);
      await expectLater(
        () => repo.saveTag(g.id, label: ' ', color: GridCellColor.red),
        throwsArgumentError,
      );
    });

    test('notes are searchable', () async {
      final g = await timetable();
      await repo.saveCell(
        g.id,
        GridCell(
          rowId: g.rows.first.id,
          columnId: g.columns.first.id,
          note: 'Pergel getir',
        ),
      );
      expect(await repo.searchGrids('pergel').first, hasLength(1));
    });
  });
}
