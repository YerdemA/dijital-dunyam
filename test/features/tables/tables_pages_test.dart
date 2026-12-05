import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/text_input_dialog.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/tables/data/drift_grid_repository.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_layout.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_cell_dialog.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_editor_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_share_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_style_dialogs.dart';
import 'package:dijital_dunyam/features/tables/presentation/new_grid_flow.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_snapshot.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);

  Future<DriftGridRepository> openTables(
    WidgetTester tester, {
    Future<void> Function(DriftGridRepository repo)? seed,
    Size size = phone,
  }) async {
    final deps = TestDeps();
    final repo = DriftGridRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('tables')));
    await tester.pumpAndSettle();
    return repo;
  }

  Future<List<Grid>> grids(
    WidgetTester tester,
    DriftGridRepository repo,
  ) async => (await tester.runAsync(repo.getGrids))!;

  Future<Grid> only(WidgetTester tester, DriftGridRepository repo) async =>
      (await grids(tester, repo)).single;

  Future<List<GridCell>> cells(
    WidgetTester tester,
    DriftGridRepository repo,
    String id,
  ) async => (await tester.runAsync(() => repo.getCells(id)))!;

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  List<String> labels(List<GridLine> lines) => [for (final l in lines) l.label];

  Future<Grid> createFromTemplate(
    WidgetTester tester,
    DriftGridRepository repo,
    GridKind kind,
  ) async {
    await tapKey(tester, TablesPage.newTableKey);
    await tapKey(tester, gridTemplateKey(kind));
    return await only(tester, repo);
  }

  testWidgets('empty state; the library card counts tables', (tester) async {
    await openTables(tester);
    expect(find.text(l10n.emptyTablesMessage), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryTablesCount(0)), findsOneWidget);
  });

  testWidgets('timetable template: weekdays × 8 lessons, opens the editor', (
    tester,
  ) async {
    final repo = await openTables(tester);
    await tester.tap(find.text(l10n.emptyAddFirst));
    await tester.pumpAndSettle();
    expect(find.text(l10n.tableTemplatePrompt), findsOneWidget);
    await tapKey(tester, gridTemplateKey(GridKind.lessons));

    final g = await only(tester, repo);
    expect(g.name, 'Ders programı');
    expect(g.kind, GridKind.lessons);
    expect(labels(g.columns), [
      'Pazartesi',
      'Salı',
      'Çarşamba',
      'Perşembe',
      'Cuma',
    ]);
    expect(labels(g.rows), [for (var n = 1; n <= 8; n++) '$n. ders']);
    expect(find.byType(GridEditorPage), findsOneWidget);
    expect(find.text('Pazartesi'), findsOneWidget);
    expect(find.text('1. ders'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(TablesPage.cardKey(g.id)), findsOneWidget);
    expect(find.text(l10n.gridSize(8, 5)), findsOneWidget);
  });

  testWidgets('sport and blank templates', (tester) async {
    final repo = await openTables(tester);
    final sport = await createFromTemplate(tester, repo, GridKind.sport);
    expect(labels(sport.columns), hasLength(7));
    expect(sport.columns.last.label, 'Pazar');
    expect(labels(sport.rows), [
      '1. hareket',
      '2. hareket',
      '3. hareket',
      '4. hareket',
    ]);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tapKey(tester, TablesPage.newTableKey);
    await tapKey(tester, gridTemplateKey(GridKind.blank));
    final blank = (await grids(
      tester,
      repo,
    )).firstWhere((g) => g.kind == GridKind.blank);
    expect(blank.name, 'Boş tablo');
    expect(labels(blank.rows), ['1', '2', '3']);
    expect(labels(blank.columns), ['A', 'B', 'C']);
  });

  testWidgets('a cell gets text and color, then is cleared', (tester) async {
    final repo = await openTables(tester);
    final g = await createFromTemplate(tester, repo, GridKind.lessons);
    final r = g.rows.first;
    final c = g.columns[1];

    await tapKey(tester, GridTable.cellKey(r.id, c.id));
    expect(find.text('1. ders · Salı'), findsOneWidget);
    await tester.enterText(find.byKey(GridCellDialogKeys.field), ' Matematik ');
    await tapKey(tester, GridCellDialogKeys.color(GridCellColor.blue));
    await tapKey(tester, GridCellDialogKeys.save);
    expect(await cells(tester, repo, g.id), [
      GridCell(
        rowId: r.id,
        columnId: c.id,
        text: 'Matematik',
        color: GridCellColor.blue,
      ),
    ]);
    expect(find.text('Matematik'), findsOneWidget);

    // Cancel keeps it.
    await tapKey(tester, GridTable.cellKey(r.id, c.id));
    await tester.enterText(find.byKey(GridCellDialogKeys.field), 'Fizik');
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    expect(find.text('Matematik'), findsOneWidget);

    await tapKey(tester, GridTable.cellKey(r.id, c.id));
    await tapKey(tester, GridCellDialogKeys.clear);
    expect(await cells(tester, repo, g.id), isEmpty);
    expect(find.text('Matematik'), findsNothing);
  });

  testWidgets('header menu: insert, rename and delete a column with undo', (
    tester,
  ) async {
    final repo = await openTables(tester, size: const Size(1200, 800));
    final g = await createFromTemplate(tester, repo, GridKind.lessons);
    final cuma = g.columns.last;

    // Cuma → insert to its right: the next day.
    await tapKey(tester, GridTable.headerKey(GridAxis.column, cuma.id));
    await tapKey(tester, GridEditorPage.insertAfterKey);
    expect(
      (await only(tester, repo)).columns.map((l) => l.label).last,
      'Cumartesi',
    );

    // Rename Pazartesi.
    final pzt = g.columns.first;
    await tapKey(tester, GridTable.headerKey(GridAxis.column, pzt.id));
    await tapKey(tester, GridEditorPage.renameLineKey);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'Pzt');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect((await only(tester, repo)).columns.first.label, 'Pzt');
    expect(find.text('Pzt'), findsOneWidget);

    // Delete it (with a cell), then undo.
    await tester.runAsync(
      () => repo.setCell(g.id, g.rows.first.id, pzt.id, text: 'Tarih'),
    );
    await tester.pumpAndSettle();
    await tapKey(tester, GridTable.headerKey(GridAxis.column, pzt.id));
    await tapKey(tester, GridEditorPage.deleteLineKey);
    expect(find.text(l10n.gridColumnDeleted), findsOneWidget);
    expect((await only(tester, repo)).columns, hasLength(5));
    expect(await cells(tester, repo, g.id), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    final restored = await only(tester, repo);
    expect(restored.columns.first.label, 'Pzt');
    expect((await cells(tester, repo, g.id)).single.text, 'Tarih');
  });

  testWidgets('rows: "+" adds the next lesson; insert above; last stays', (
    tester,
  ) async {
    final r = await openTables(
      tester,
      seed: (repo) => repo.createGrid(
        name: 'Tek',
        kind: GridKind.lessons,
        rows: ['1. ders'],
        columns: ['Pazartesi'],
      ),
    );
    final g = await only(tester, r);
    await tester.tap(find.text('Tek'));
    await tester.pumpAndSettle();

    // The only row cannot be deleted.
    await tapKey(tester, GridTable.headerKey(GridAxis.row, g.rows.single.id));
    final delete = tester.widget<PopupMenuItem<Object?>>(
      find.byKey(GridEditorPage.deleteLineKey),
    );
    expect(delete.enabled, isFalse);
    await tapKey(tester, GridEditorPage.insertBeforeKey);
    expect(labels((await only(tester, r)).rows), ['2. ders', '1. ders']);

    await tapKey(tester, GridTable.addRowKey);
    expect(labels((await only(tester, r)).rows), [
      '2. ders',
      '1. ders',
      '3. ders',
    ]);
    await tapKey(tester, GridTable.addColumnKey);
    expect(labels((await only(tester, r)).columns), ['Pazartesi', 'Salı']);
  });

  testWidgets('rename and delete the table from the editor, with undo', (
    tester,
  ) async {
    final repo = await openTables(tester);
    final g = await createFromTemplate(tester, repo, GridKind.blank);

    await tapKey(tester, GridEditorPage.titleKey);
    await tester.enterText(find.byKey(textInputDialogFieldKey), '9-A');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect((await only(tester, repo)).name, '9-A');

    await tapKey(tester, GridEditorPage.menuKey);
    await tapKey(tester, GridEditorPage.deleteKey);
    expect(find.byType(TablesPage), findsOneWidget);
    expect(find.text(l10n.tableDeleted), findsOneWidget);
    expect(await grids(tester, repo), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.byKey(TablesPage.cardKey(g.id)), findsOneWidget);
    expect(find.text('9-A'), findsOneWidget);
  });

  testWidgets('right-click delete in the list', (tester) async {
    final repo = await openTables(
      tester,
      seed: (repo) => repo.createGrid(
        name: 'Spor',
        kind: GridKind.sport,
        rows: ['1'],
        columns: ['A'],
      ),
    );
    await tester.tap(find.text('Spor'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.tableDelete));
    await tester.pumpAndSettle();
    expect(await grids(tester, repo), isEmpty);
    expect(find.text(l10n.emptyTablesMessage), findsOneWidget);
  });

  testWidgets('zoom: buttons and Ctrl +/−/0 resize the cells', (tester) async {
    final repo = await openTables(tester);
    final g = await createFromTemplate(tester, repo, GridKind.blank);
    final cell = find.byKey(GridTable.cellKey(g.rows[0].id, g.columns[0].id));
    double width() => tester.getSize(cell).width;
    expect(width(), AppSizes.gridCellWidth);

    await tapKey(tester, GridEditorPage.zoomInKey);
    expect(width(), closeTo(AppSizes.gridCellWidth * 1.2, 0.01));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.sendKeyEvent(LogicalKeyboardKey.minus);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(width(), closeTo(AppSizes.gridCellWidth * 0.8, 0.01));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(width(), AppSizes.gridCellWidth);

    for (var i = 0; i < 10; i++) {
      await tester.tap(find.byKey(GridEditorPage.zoomOutKey));
    }
    await tester.pumpAndSettle();
    expect(width(), closeTo(AppSizes.gridCellWidth * 0.6, 0.01));
    expect(
      tester
          .widget<IconButton>(find.byKey(GridEditorPage.zoomOutKey))
          .onPressed,
      isNull,
    );
  });

  testWidgets('headers stay while the table scrolls', (tester) async {
    final repo = await openTables(
      tester,
      seed: (repo) => repo.createGrid(
        name: 'Uzun',
        kind: GridKind.lessons,
        rows: [for (var n = 1; n <= 20; n++) '$n'],
        columns: GridTemplates.dayNames(l10n),
      ),
    );
    final g = await only(tester, repo);
    await tester.tap(find.text('Uzun'));
    await tester.pumpAndSettle();
    final monday = find.byKey(
      GridTable.headerKey(GridAxis.column, g.columns.first.id),
    );
    final lesson1 = find.byKey(
      GridTable.headerKey(GridAxis.row, g.rows.first.id),
    );
    final cell = find.byKey(
      GridTable.cellKey(g.rows.first.id, g.columns.first.id),
    );
    final mondayAt = tester.getTopLeft(monday);
    final lessonAt = tester.getTopLeft(lesson1);
    final cellAt = tester.getTopLeft(cell);

    await tester.drag(find.byType(GridTable), const Offset(-150, -100));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(cell).dx, lessThan(cellAt.dx));
    expect(tester.getTopLeft(cell).dy, lessThan(cellAt.dy));
    // The header row stays on top, the header column on the left.
    expect(tester.getTopLeft(monday).dy, mondayAt.dy);
    expect(tester.getTopLeft(monday).dx, lessThan(mondayAt.dx));
    expect(tester.getTopLeft(lesson1).dx, lessonAt.dx);
    expect(tester.getTopLeft(lesson1).dy, lessThan(lessonAt.dy));
  });

  testWidgets('quick add "Tablo" creates a table and opens it', (tester) async {
    final deps = TestDeps();
    final repo = DriftGridRepository(deps.db);
    await tester.pumpAppAt(phone, deps: deps);
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.quickAddTable));
    await tester.pumpAndSettle();
    await tapKey(tester, gridTemplateKey(GridKind.sport));
    expect(find.byType(GridEditorPage), findsOneWidget);
    expect((await only(tester, repo)).kind, GridKind.sport);
  });

  test('new line labels', () {
    final now = DateTime.utc(2026);
    Grid grid(GridKind kind, List<String> columns) => Grid(
      id: 'g',
      name: 'n',
      kind: kind,
      rows: [const GridLine(id: 'r', label: '1')],
      columns: [
        for (final (i, c) in columns.indexed) GridLine(id: '$i', label: c),
      ],
      createdAt: now,
      updatedAt: now,
    );
    final week = grid(GridKind.sport, GridTemplates.dayNames(l10n));
    expect(
      GridTemplates.newLine(l10n, week, GridAxis.column, 7),
      'H',
      reason: 'all days taken → a letter',
    );
    final days = grid(GridKind.lessons, ['Cuma']);
    expect(GridTemplates.newLine(l10n, days, GridAxis.column, 1), 'Cumartesi');
    expect(GridTemplates.newLine(l10n, days, GridAxis.column, 0), 'A');
    expect(GridTemplates.newLine(l10n, days, GridAxis.row, 1), '2. ders');
    expect(
      GridTemplates.newLine(l10n, grid(GridKind.blank, ['A']), GridAxis.row, 1),
      '2',
    );
    expect([0, 1, 25, 26, 27, 51, 52, 701, 702].map(GridTemplates.letter), [
      'A',
      'B',
      'Z',
      'AA',
      'AB',
      'AZ',
      'BA',
      'ZZ',
      'AAA',
    ]);
  });

  group('image export', () {
    Future<(TestDeps, Grid)> openShare(
      WidgetTester tester, {
      FakeFileExporter? exporter,
    }) async {
      final deps = TestDeps(exporter: exporter);
      final repo = DriftGridRepository(deps.db);
      final g = (await tester.runAsync(() async {
        final g = await repo.createGrid(
          name: '9/A Ders',
          kind: GridKind.lessons,
          rows: [for (var n = 1; n <= 8; n++) '$n. ders'],
          columns: GridTemplates.dayNames(l10n).take(5).toList(),
        );
        await repo.setCell(g.id, g.rows[2].id, g.columns[4].id, text: 'Kimya');
        return g;
      }))!;
      await tester.pumpAppAt(phone, deps: deps);
      await tester.tap(find.text(l10n.navLibrary));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryPage.cardKey('tables')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('9/A Ders'));
      await tester.pumpAndSettle();
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.shareKey);
      return (deps, g);
    }

    testWidgets('the preview holds every cell; "Paylaş" sends a PNG', (
      tester,
    ) async {
      final (deps, g) = await openShare(tester);
      expect(find.byType(GridSharePage), findsOneWidget);
      final preview = find.byKey(GridSharePage.previewKey);
      for (final text in ['Cuma', '8. ders', 'Kimya', '9/A Ders']) {
        expect(
          find.descendant(of: preview, matching: find.text(text)),
          findsOneWidget,
        );
      }
      // 100 %: header column + 5 days wide, header row + 8 lessons tall.
      final grid = tester.getSize(
        find.descendant(of: preview, matching: find.byType(GridCorner)),
      );
      expect(
        grid,
        const Size(AppSizes.gridHeaderWidth, AppSizes.gridHeaderHeight),
      );
      expect(find.text(l10n.tableShareAction), findsOneWidget);

      await tester.runAsync(() async {
        await tester.tap(find.byKey(GridSharePage.exportKey));
        // toImage / toByteData need real async.
        for (var i = 0; i < 50 && deps.exporter.exports.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      final export = deps.exporter.exports.single;
      expect(export.fileName, '9-A Ders.png');
      expect(export.bytes.sublist(0, 8), [137, 80, 78, 71, 13, 10, 26, 10]);
      // Width in the PNG header (big endian at byte 16).
      final width = ByteData.sublistView(export.bytes).getUint32(16);
      const logical =
          AppSizes.gridHeaderWidth +
          5 * AppSizes.gridCellWidth +
          2 * AppSpacing.lg;
      expect(width, (logical * GridImage.pixelRatio).round());
      expect(find.text(l10n.tableImageSaved), findsNothing);
    });

    testWidgets('desktop: "PNG olarak kaydet" confirms the save', (
      tester,
    ) async {
      final exporter = FakeFileExporter(savesToFile: true)
        ..result = FileExportResult.saved;
      final (deps, _) = await openShare(tester, exporter: exporter);
      expect(find.text(l10n.tableSaveAction), findsOneWidget);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(GridSharePage.exportKey));
        for (var i = 0; i < 50 && deps.exporter.exports.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
      expect(deps.exporter.exports, hasLength(1));
      expect(find.text(l10n.tableImageSaved), findsOneWidget);
    });
    Future<void> waitFor(WidgetTester tester, bool Function() done) =>
        tester.runAsync(() async {
          for (var i = 0; i < 100 && !done(); i++) {
            await Future<void>.delayed(const Duration(milliseconds: 20));
            await tester.pump();
          }
        });

    testWidgets('PDF: an A4 page of the preview is shared', (tester) async {
      final (deps, _) = await openShare(tester);
      await tester.tap(find.byKey(GridSharePage.pdfKey));
      await waitFor(tester, () => deps.exporter.exports.isNotEmpty);
      await tester.pumpAndSettle();
      final export = deps.exporter.exports.single;
      expect(export.fileName, '9-A Ders.pdf');
      expect(export.type, ExportFileType.pdf);
      expect(String.fromCharCodes(export.bytes.sublist(0, 5)), '%PDF-');
    });

    testWidgets('"Yazdır" sends the PDF to the printer; failure is told', (
      tester,
    ) async {
      final (deps, _) = await openShare(tester);
      await tester.tap(find.byKey(GridSharePage.printKey));
      await waitFor(tester, () => deps.printer.printed.isNotEmpty);
      await tester.pumpAndSettle();
      final printed = deps.printer.printed.single;
      expect(printed.name, '9/A Ders');
      expect(String.fromCharCodes(printed.pdf.sublist(0, 5)), '%PDF-');

      deps.printer.error = Exception('no printer');
      await tester.tap(find.byKey(GridSharePage.printKey));
      await waitFor(
        tester,
        () => find.text(l10n.tablePrintFailed).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.tablePrintFailed), findsOneWidget);
    });
  });

  test('file names avoid characters Windows forbids', () {
    expect(GridSharePage.fileName('9/A: Ders?'), '9-A- Ders-.png');
    expect(GridSharePage.fileName('Spor. '), 'Spor.png');
    expect(GridSharePage.fileName('///'), '---.png');
  });

  test('pixel ratio keeps big tables within the limit', () {
    expect(GridImage.ratioFor(const Size(640, 520)), GridImage.pixelRatio);
    final big = GridImage.ratioFor(const Size(5700, 2900));
    expect(5700 * big, closeTo(GridImage.maxSide, 0.001));
  });

  group('rich cells (10.1)', () {
    Future<void> setType(
      WidgetTester tester,
      GridLine column,
      GridCellType type,
    ) async {
      await tapKey(tester, GridTable.headerKey(GridAxis.column, column.id));
      await tapKey(tester, GridEditorPage.columnTypeKey);
      await tapKey(tester, GridTypeDialogKeys.option(type));
    }

    testWidgets('a tick-box column ticks with one tap', (tester) async {
      final repo = await openTables(tester, size: const Size(1200, 800));
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final a = g.columns.first;
      final r = g.rows.first;
      await setType(tester, a, GridCellType.checkbox);
      expect((await only(tester, repo)).typeOf(a.id), GridCellType.checkbox);
      // Every cell of the column shows an empty box.
      expect(find.byIcon(Icons.check_box_outline_blank), findsNWidgets(3));

      await tapKey(tester, GridTable.cellKey(r.id, a.id));
      expect((await cells(tester, repo, g.id)).single.checked, isTrue);
      expect(find.byIcon(Icons.check_box), findsOneWidget);
      await tapKey(tester, GridTable.cellKey(r.id, a.id));
      expect((await cells(tester, repo, g.id)).single.checked, isFalse);
    });

    testWidgets('a tag column: new tag, pick, rename and delete', (
      tester,
    ) async {
      final repo = await openTables(tester, size: const Size(1200, 800));
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final b = g.columns[1];
      final [r1, r2, _] = g.rows;
      await setType(tester, b, GridCellType.tag);

      // First tap: no tags yet → "Yeni etiket".
      await tapKey(tester, GridTable.cellKey(r1.id, b.id));
      await tapKey(tester, GridTagPickerKeys.add);
      await tester.enterText(find.byKey(GridTagDialogKeys.label), 'Bacak günü');
      await tapKey(tester, GridTagDialogKeys.color(GridCellColor.red));
      await tapKey(tester, GridTagDialogKeys.save);
      var grid = await only(tester, repo);
      final tag = grid.tags.single;
      expect((tag.label, tag.color), ('Bacak günü', GridCellColor.red));
      expect((await cells(tester, repo, g.id)).single.tagId, tag.id);
      expect(find.widgetWithText(GridTagChip, 'Bacak günü'), findsOneWidget);

      // Reused in another cell.
      await tapKey(tester, GridTable.cellKey(r2.id, b.id));
      await tapKey(tester, GridTagPickerKeys.option(tag.id));
      expect(find.widgetWithText(GridTagChip, 'Bacak günü'), findsNWidgets(2));

      // Rename from the table menu.
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.tagsKey);
      await tapKey(tester, GridTagDialogKeys.row(tag.id));
      await tester.enterText(find.byKey(GridTagDialogKeys.label), 'Sırt günü');
      await tapKey(tester, GridTagDialogKeys.save);
      grid = await only(tester, repo);
      expect(grid.tags.single.label, 'Sırt günü');
      // Delete it: taken off both cells.
      await tapKey(tester, GridTagDialogKeys.row(tag.id));
      await tapKey(tester, GridTagDialogKeys.delete);
      await tester.tap(find.text(l10n.done));
      await tester.pumpAndSettle();
      expect((await only(tester, repo)).tags, isEmpty);
      expect(await cells(tester, repo, g.id), isEmpty);
      expect(find.byType(GridTagChip), findsNothing);
    });

    testWidgets('a date column picks a date with one tap', (tester) async {
      final repo = await openTables(tester, size: const Size(1200, 800));
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final c = g.columns.last;
      final r = g.rows.first;
      await setType(tester, c, GridCellType.date);
      await tapKey(tester, GridTable.cellKey(r.id, c.id));
      final ok = MaterialLocalizations.of(
        tester.element(find.byType(DatePickerDialog)),
      ).okButtonLabel;
      await tester.tap(find.text(ok));
      await tester.pumpAndSettle();
      final date = (await cells(tester, repo, g.id)).single.date!;
      final now = DateTime.now();
      expect(date, DateTime.utc(now.year, now.month, now.day));
    });

    testWidgets('long press opens everything: box, emoji, note', (
      tester,
    ) async {
      final repo = await openTables(tester, size: const Size(1200, 900));
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final c = g.columns.first;
      final r = g.rows.first;
      await tester.longPress(find.byKey(GridTable.cellKey(r.id, c.id)));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(GridCellDialogKeys.field), 'Koşu');
      await tapKey(tester, GridCellDialogKeys.checkbox);
      await tapKey(tester, GridCellDialogKeys.done);
      await tester.ensureVisible(find.byKey(GridCellDialogKeys.emoji('🏃')));
      await tester.pumpAndSettle();
      await tapKey(tester, GridCellDialogKeys.emoji('🏃'));
      await tester.ensureVisible(find.byKey(GridCellDialogKeys.note));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(GridCellDialogKeys.note), ' 5 km ');
      await tapKey(tester, GridCellDialogKeys.save);

      final cell = (await cells(tester, repo, g.id)).single;
      expect(cell.text, 'Koşu');
      expect(cell.checked, isTrue);
      expect(cell.emoji, '🏃');
      expect(cell.note, '5 km');
      expect(find.text('🏃 Koşu'), findsOneWidget);
      expect(find.byKey(GridCellBox.noteMarkKey), findsOneWidget);
    });
  });

  group('layout and look (10.2)', () {
    const wide = Size(1200, 900);

    Future<void> headerMenu(
      WidgetTester tester,
      GridAxis axis,
      GridLine line,
      Key action,
    ) async {
      await tapKey(tester, GridTable.headerKey(axis, line.id));
      await tapKey(tester, action);
    }

    double widthOf(WidgetTester tester, GridLine column) => tester
        .getSize(find.byKey(GridTable.headerKey(GridAxis.column, column.id)))
        .width;

    testWidgets('column look: bold, color, size; reset size', (tester) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final b = g.columns[1];
      await headerMenu(tester, GridAxis.column, b, GridEditorPage.lineLookKey);
      await tapKey(tester, GridStyleKeys.bold);
      await tapKey(tester, GridStyleKeys.color(GridCellColor.teal));
      await tapKey(tester, GridStyleKeys.textSize(GridTextSize.large));
      await tapKey(tester, GridStyleKeys.save);
      final line = (await only(tester, repo)).columns[1];
      expect(line.bold, isTrue);
      expect(line.color, GridCellColor.teal);
      expect(line.textSize, GridTextSize.large);

      // Drag the header's edge 56 px wider.
      final before = widthOf(tester, b);
      await tester.drag(
        find.byKey(GridTable.resizeKey(GridAxis.column, b.id)),
        const Offset(56, 0),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(widthOf(tester, b), greaterThan(before));
      final size = (await only(tester, repo)).columns[1].size;
      expect(size, greaterThan(1));

      await headerMenu(tester, GridAxis.column, b, GridEditorPage.resetSizeKey);
      expect((await only(tester, repo)).columns[1].size, 1);
    });

    testWidgets('hide a column, undo, hide again, show from the menu', (
      tester,
    ) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final a = g.columns.first;
      await headerMenu(tester, GridAxis.column, a, GridEditorPage.hideKey);
      expect(
        find.byKey(GridTable.headerKey(GridAxis.column, a.id)),
        findsNothing,
      );
      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(GridTable.headerKey(GridAxis.column, a.id)), findsOne);

      await headerMenu(tester, GridAxis.column, a, GridEditorPage.hideKey);
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.hiddenKey);
      await tapKey(tester, GridStyleKeys.show(a.id));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect((await only(tester, repo)).hiddenColumns, isEmpty);
      expect(find.byKey(GridTable.headerKey(GridAxis.column, a.id)), findsOne);
    });

    testWidgets('move and duplicate lines from the header menu', (
      tester,
    ) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      await headerMenu(
        tester,
        GridAxis.column,
        g.columns.first,
        GridEditorPage.moveAfterKey,
      );
      expect(labels((await only(tester, repo)).columns), ['B', 'A', 'C']);
      await headerMenu(
        tester,
        GridAxis.row,
        g.rows.last,
        GridEditorPage.moveBeforeKey,
      );
      expect(labels((await only(tester, repo)).rows), ['1', '3', '2']);
      await headerMenu(
        tester,
        GridAxis.row,
        g.rows.first,
        GridEditorPage.duplicateLineKey,
      );
      expect(labels((await only(tester, repo)).rows), [
        '1',
        l10n.gridCopyLabel('1'),
        '3',
        '2',
      ]);
    });

    testWidgets('long-press a header and drop it on another', (tester) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final a = find.byKey(
        GridTable.headerKey(GridAxis.column, g.columns[0].id),
      );
      final c = find.byKey(
        GridTable.headerKey(GridAxis.column, g.columns[2].id),
      );
      final gesture = await tester.startGesture(tester.getCenter(a));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveTo(tester.getCenter(c));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(labels((await only(tester, repo)).columns), ['B', 'C', 'A']);
    });

    testWidgets('table look: theme and header color', (tester) async {
      final repo = await openTables(tester, size: wide);
      await createFromTemplate(tester, repo, GridKind.blank);
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.tableLookKey);
      await tapKey(tester, GridStyleKeys.theme(GridTheme.colorful));
      await tapKey(tester, GridStyleKeys.headerColor(GridCellColor.purple));
      await tapKey(tester, GridStyleKeys.save);
      final style = (await only(tester, repo)).style;
      expect(style.theme, GridTheme.colorful);
      expect(style.headerColor, GridCellColor.purple);
    });

    testWidgets('merge cells from the cell editor, then unmerge', (
      tester,
    ) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      final r = g.rows.first;
      final a = g.columns.first;
      await tester.runAsync(
        () => repo.setCell(g.id, r.id, a.id, text: 'Öğle arası'),
      );
      await tester.pumpAndSettle();
      final cell = find.byKey(GridTable.cellKey(r.id, a.id));
      final single = tester.getSize(cell);

      await tester.longPress(cell);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(GridCellDialogKeys.merge));
      await tester.pumpAndSettle();
      await tapKey(tester, GridCellDialogKeys.merge);
      await tapKey(tester, GridStyleKeys.columnsMore);
      await tapKey(tester, GridStyleKeys.columnsMore);
      // Three columns is the whole width: no more.
      expect(
        tester
            .widget<IconButton>(find.byKey(GridStyleKeys.columnsMore))
            .onPressed,
        isNull,
      );
      await tapKey(tester, GridStyleKeys.merge);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.gridMergeSize(1, 3)), findsOneWidget);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();

      final grid = await only(tester, repo);
      expect(GridLayout.of(grid).blocks.single.columnSpan, 3);
      expect(tester.getSize(cell).width, closeTo(single.width * 3, 0.5));
      expect(find.text('Öğle arası'), findsOneWidget);

      await tester.longPress(cell);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(GridCellDialogKeys.merge));
      await tester.pumpAndSettle();
      await tapKey(tester, GridCellDialogKeys.merge);
      await tapKey(tester, GridStyleKeys.unmerge);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect((await only(tester, repo)).style.merges, isEmpty);
    });

    testWidgets('duplicate the table: the copy opens', (tester) async {
      final repo = await openTables(tester, size: wide);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.duplicateKey);
      final all = await grids(tester, repo);
      expect(all, hasLength(2));
      final copy = all.firstWhere((x) => x.id != g.id);
      expect(copy.name, l10n.gridCopyLabel(g.name));
      expect(find.text(copy.name), findsOneWidget);
    });
  });
  group('templates (10.3)', () {
    for (final kind in [
      GridKind.chores,
      GridKind.meals,
      GridKind.shopping,
      GridKind.tracker,
      GridKind.shifts,
      GridKind.travel,
    ]) {
      testWidgets('ready template: ${kind.name}', (tester) async {
        final repo = await openTables(tester);
        await tapKey(tester, TablesPage.newTableKey);
        await tester.ensureVisible(find.byKey(gridTemplateKey(kind)));
        await tester.pumpAndSettle();
        await tapKey(tester, gridTemplateKey(kind));
        final g = await only(tester, repo);
        final spec = GridTemplates.spec(l10n, kind);
        expect(g.kind, kind);
        expect(g.name, kind.label(l10n));
        expect(labels(g.rows), spec.rows);
        expect(labels(g.columns), spec.columns);
        expect(g.tags.map((t) => t.label), spec.tags.map((t) => t.label));
        expect(await cells(tester, repo, g.id), hasLength(spec.cells.length));
        expect(find.text(g.name), findsWidgets);
      });
    }

    testWidgets('chores: tap ticks; "Yeni hafta" opens an unticked copy', (
      tester,
    ) async {
      final repo = await openTables(tester, size: const Size(1200, 900));
      final g = await createFromTemplate(tester, repo, GridKind.chores);
      await tapKey(tester, GridTable.cellKey(g.rows[0].id, g.columns[0].id));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect((await cells(tester, repo, g.id)).single.checked, isTrue);

      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.newWeekKey);
      final all = await grids(tester, repo);
      expect(all, hasLength(2));
      final copy = all.firstWhere((x) => x.id != g.id);
      expect(copy.name, g.name);
      expect((await cells(tester, repo, copy.id)).single.checked, isFalse);
      expect(find.text(l10n.gridNewWeekDone), findsOneWidget);
    });

    testWidgets('"Yeni hafta" is hidden without tick boxes', (tester) async {
      final repo = await openTables(tester);
      await createFromTemplate(tester, repo, GridKind.meals);
      await tapKey(tester, GridEditorPage.menuKey);
      expect(find.byKey(GridEditorPage.newWeekKey), findsNothing);
    });

    testWidgets('save as template, make a table from it, delete it', (
      tester,
    ) async {
      final repo = await openTables(tester);
      final g = await createFromTemplate(tester, repo, GridKind.blank);
      await tester.runAsync(
        () => repo.setCell(g.id, g.rows[0].id, g.columns[0].id, text: 'Not'),
      );
      await tapKey(tester, GridEditorPage.menuKey);
      await tapKey(tester, GridEditorPage.saveTemplateKey);
      expect(find.text(l10n.gridTemplateSaved), findsOneWidget);
      final template = (await tester.runAsync(
        () => repo.watchTemplates().first,
      ))!.single;
      // Not among the tables.
      expect(await grids(tester, repo), hasLength(1));

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapKey(tester, TablesPage.newTableKey);
      expect(find.text(l10n.gridMyTemplates), findsOneWidget);
      await tapKey(tester, savedTemplateKey(template.id));
      final all = await grids(tester, repo);
      expect(all, hasLength(2));
      final made = all.firstWhere((x) => x.id != g.id);
      expect(made.name, template.name);
      expect((await cells(tester, repo, made.id)).single.text, 'Not');

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tapKey(tester, TablesPage.newTableKey);
      await tapKey(tester, deleteTemplateKey(template.id));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(savedTemplateKey(template.id)), findsNothing);
      expect(find.text(l10n.gridMyTemplates), findsNothing);
    });
  });
  group('today (10.4)', () {
    testWidgets("today's column is marked; the Today switch is stored", (
      tester,
    ) async {
      // A Wednesday: the column is on screen (weekend ones may be scrolled
      // away on the test surface).
      final wednesday = DateTime(2026, 12, 2, 10);
      await withClock(Clock.fixed(wednesday), () async {
        final repo = await openTables(tester);
        final g = await createFromTemplate(tester, repo, GridKind.sport);
        final today = GridTemplates.todayLine(l10n, g, wednesday)!;
        expect(today.axis, GridAxis.column);
        expect(
          find.descendant(
            of: find.byKey(GridTable.headerKey(GridAxis.column, today.line.id)),
            matching: find.byKey(GridHeaderBox.todayMarkKey),
          ),
          findsOneWidget,
        );
        await tapKey(tester, GridEditorPage.menuKey);
        await tapKey(tester, GridEditorPage.showOnTodayKey);
        expect((await only(tester, repo)).style.showOnToday, isTrue);
        await tapKey(tester, GridEditorPage.menuKey);
        await tapKey(tester, GridEditorPage.showOnTodayKey);
        expect((await only(tester, repo)).style.showOnToday, isFalse);
      });
    });

    testWidgets('no day lines: no mark and no Today switch', (tester) async {
      final repo = await openTables(tester);
      await createFromTemplate(tester, repo, GridKind.blank);
      expect(find.byKey(GridHeaderBox.todayMarkKey), findsNothing);
      await tapKey(tester, GridEditorPage.menuKey);
      expect(find.byKey(GridEditorPage.showOnTodayKey), findsNothing);
    });
  });
}
