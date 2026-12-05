import 'dart:convert';

import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/widgets/text_input_dialog.dart';
import 'package:dijital_dunyam/features/diagrams/data/drift_diagram_repository.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_edits.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_layout.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_editor_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_presentation_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagrams_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/new_diagram_flow.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_painter.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const desktop = Size(1200, 900);

  Future<(TestDeps, DriftDiagramRepository)> openDiagrams(
    WidgetTester tester, {
    Future<void> Function(DriftDiagramRepository repo)? seed,
    Size size = desktop,
  }) async {
    final deps = TestDeps();
    final repo = DriftDiagramRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('diagrams')));
    await tester.pumpAndSettle();
    return (deps, repo);
  }

  Future<Diagram> only(
    WidgetTester tester,
    DriftDiagramRepository repo,
  ) async => (await tester.runAsync(repo.getDiagrams))!.single;

  /// Lets the editor's debounced save reach the database.
  Future<void> saved(WidgetTester tester) async {
    await tester.pump(DiagramEditorPage.saveDelay);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  DiagramPainter painter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find
                    .descendant(
                      of: find.byKey(DiagramEditorPage.canvasKey),
                      matching: find.byType(CustomPaint),
                    )
                    .first,
              )
              .painter!
          as DiagramPainter;

  /// Screen position of a canvas point.
  Offset at(WidgetTester tester, Offset canvasPoint) {
    final p = painter(tester);
    return tester.getTopLeft(find.byKey(DiagramEditorPage.canvasKey)) +
        p.pan +
        canvasPoint * p.scale;
  }

  Offset centerOf(DiagramNode n) => Offset(n.centerX, n.centerY);

  /// A single tap (waits out the double-tap window).
  Future<void> tapCanvas(WidgetTester tester, Offset canvasPoint) async {
    await tester.tapAt(at(tester, canvasPoint));
    await tester.pump(kDoubleTapTimeout + const Duration(milliseconds: 20));
    await tester.pumpAndSettle();
  }

  const two = DiagramDoc(
    nodes: [
      DiagramNode(
        id: 'a',
        shape: DiagramShape.rounded,
        x: 0,
        y: 0,
        width: 160,
        height: 80,
        text: 'Bir',
      ),
      DiagramNode(
        id: 'b',
        shape: DiagramShape.rectangle,
        x: 320,
        y: 160,
        width: 160,
        height: 80,
        text: 'İki',
      ),
    ],
  );

  Future<(TestDeps, DriftDiagramRepository, Diagram)> openEditor(
    WidgetTester tester, {
    DiagramDoc doc = two,
  }) async {
    final (deps, repo) = await openDiagrams(
      tester,
      seed: (repo) =>
          repo.createDiagram(name: 'Plan', kind: DiagramKind.blank, doc: doc),
    );
    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();
    return (deps, repo, await only(tester, repo));
  }

  testWidgets('empty state; a template makes a diagram and opens it', (
    tester,
  ) async {
    final (_, repo) = await openDiagrams(tester);
    expect(find.text(l10n.emptyDiagramsMessage), findsOneWidget);
    await tester.tap(find.text(l10n.emptyAddFirst));
    await tester.pumpAndSettle();
    expect(find.text(l10n.diagramTemplatePrompt), findsOneWidget);
    await tapKey(tester, diagramTemplateKey(DiagramKind.steps));
    final d = await only(tester, repo);
    expect(d.name, l10n.diagramKindSteps);
    expect(d.doc.nodes, hasLength(4));
    expect(d.doc.edges, hasLength(3));
    expect(find.byType(DiagramEditorPage), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byKey(DiagramsPage.cardKey(d.id)), findsOneWidget);
    expect(find.text(l10n.diagramBoxCount(4)), findsOneWidget);
  });

  testWidgets('every template opens', (tester) async {
    final (_, repo) = await openDiagrams(tester);
    for (final kind in DiagramKind.values) {
      await tapKey(tester, DiagramsPage.newKey);
      await tester.ensureVisible(find.byKey(diagramTemplateKey(kind)));
      await tester.pumpAndSettle();
      await tapKey(tester, diagramTemplateKey(kind));
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
    }
    final all = (await tester.runAsync(repo.getDiagrams))!;
    expect(all.map((d) => d.kind).toSet(), DiagramKind.values.toSet());
    final flow = all.firstWhere((d) => d.kind == DiagramKind.flow);
    expect(flow.doc.edges.map((e) => e.label), contains('evet'));
  });

  testWidgets('add a box, write in it; undo and redo', (tester) async {
    final (_, repo, d) = await openEditor(tester, doc: const DiagramDoc());
    expect(find.text(l10n.diagramEmptyHint), findsOneWidget);
    await tapKey(tester, DiagramEditorPage.addKey);
    await tapKey(
      tester,
      DiagramEditorPage.shapeOptionKey(DiagramShape.diamond),
    );
    expect(find.byKey(DiagramEditorPage.textKey), findsOneWidget);
    await tapKey(tester, DiagramEditorPage.textKey);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'Karar?');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    await saved(tester);
    var doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes.single.shape, DiagramShape.diamond);
    expect(doc.nodes.single.text, 'Karar?');

    await tapKey(tester, DiagramEditorPage.undoKey);
    await saved(tester);
    doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes.single.text, isEmpty);
    await tapKey(tester, DiagramEditorPage.redoKey);
    await saved(tester);
    doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes.single.text, 'Karar?');
  });

  testWidgets('double-tap the canvas adds a box, a box edits its text', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(tester);
    await tester.tapAt(at(tester, const Offset(80, 400)));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(tester, const Offset(80, 400)));
    await tester.pumpAndSettle();
    await saved(tester);
    expect(
      (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.nodes,
      hasLength(3),
    );

    final a = centerOf(two.nodes.first);
    await tester.tapAt(at(tester, a));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(at(tester, a));
    await tester.pumpAndSettle();
    expect(find.text(l10n.diagramEditText), findsOneWidget);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'Başla');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    await saved(tester);
    final doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.node('a')!.text, 'Başla');
  });

  testWidgets('drag moves a box onto the grid; the corner resizes it', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(tester);
    final scale = painter(tester).scale;
    await tester.dragFrom(
      at(tester, centerOf(two.nodes.first)),
      Offset(100 * scale, 0),
    );
    await tester.pumpAndSettle();
    await saved(tester);
    var a = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc
        .node('a')!;
    expect(a.x, 96, reason: 'snapped to the 16 grid');
    expect(a.y, 0);

    await tester.dragFrom(
      at(tester, Offset(a.right, a.bottom)),
      Offset(40 * scale, 40 * scale),
    );
    await tester.pumpAndSettle();
    await saved(tester);
    a = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.node('a')!;
    expect((a.width, a.height), (208.0, 128.0));
  });

  testWidgets('pinch zoom never moves the boxes under the fingers', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(tester);
    final startScale = painter(tester).scale;

    // First finger on box a, second on box b; spread, then lift the second
    // finger first and keep moving the first one.
    final f1 = await tester.startGesture(
      at(tester, centerOf(two.nodes.first)),
      pointer: 1,
    );
    await tester.pump(const Duration(milliseconds: 20));
    await f1.moveBy(const Offset(4, 0));
    final f2 = await tester.startGesture(
      at(tester, centerOf(two.nodes.last)),
      pointer: 2,
    );
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await f1.moveBy(const Offset(-10, -10));
      await f2.moveBy(const Offset(10, 10));
      await tester.pump();
    }
    await f2.up();
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await f1.moveBy(const Offset(15, 5));
      await tester.pump();
    }
    await f1.up();
    await tester.pumpAndSettle();
    await saved(tester);

    expect(painter(tester).scale, greaterThan(startScale));
    final doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect((doc.node('a')!.x, doc.node('a')!.y), (0.0, 0.0));
    expect((doc.node('b')!.x, doc.node('b')!.y), (320.0, 160.0));
  });

  testWidgets('connect: drag the dot, or "Bağla" and tap a box', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(tester);
    final a = two.nodes.first;
    final b = two.nodes.last;
    await tapCanvas(tester, centerOf(a));
    final scale = painter(tester).scale;
    final dot = DiagramHandles.connect(a, scale).center;
    await tester.dragFrom(
      at(tester, dot),
      at(tester, centerOf(b)) - at(tester, dot),
    );
    await tester.pumpAndSettle();
    await saved(tester);
    var edges = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.edges;
    expect(edges.single.from, 'a');
    expect(edges.single.to, 'b');

    await tapCanvas(tester, centerOf(b));
    await tapKey(tester, DiagramEditorPage.connectKey);
    expect(find.text(l10n.diagramConnectHint), findsOneWidget);
    await tapCanvas(tester, centerOf(a));
    await saved(tester);
    edges = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.edges;
    expect(edges, hasLength(2));
    expect((edges.last.from, edges.last.to), ('b', 'a'));
  });

  testWidgets('arrow: select, label, elbow line, arrow heads, remove', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(
      tester,
      doc: two.copyWith(
        edges: const [DiagramEdge(id: 'e', from: 'a', to: 'b')],
      ),
    );
    // A point on the straight line between the two boxes.
    final doc0 = two.copyWith(
      edges: const [DiagramEdge(id: 'e', from: 'a', to: 'b')],
    );
    final mid = Offset.lerp(
      centerOf(doc0.nodes.first),
      centerOf(doc0.nodes.last),
      0.5,
    )!;
    await tapCanvas(tester, mid);
    expect(find.byKey(DiagramEditorPage.labelKey), findsOneWidget);
    await tapKey(tester, DiagramEditorPage.labelKey);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'sonra');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    await tapKey(tester, DiagramEditorPage.lineKey);
    await tapKey(
      tester,
      DiagramEditorPage.lineOptionKey(DiagramLineStyle.elbow),
    );
    await tapKey(tester, DiagramEditorPage.arrowStartKey);
    await tapKey(
      tester,
      DiagramEditorPage.headOptionKey(DiagramHead.openDiamond, end: false),
    );
    await tapKey(tester, DiagramEditorPage.arrowEndKey);
    await tapKey(tester, DiagramEditorPage.headOptionKey(null, end: true));
    await tapKey(tester, DiagramEditorPage.dashedKey);
    await tapKey(tester, DiagramEditorPage.endLabelsKey);
    await tester.enterText(
      find.byKey(DiagramEditorPage.startLabelFieldKey),
      '1',
    );
    await tester.enterText(
      find.byKey(DiagramEditorPage.endLabelFieldKey),
      '0..*',
    );
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    await saved(tester);
    final e = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc
        .edge('e')!;
    expect(e.label, 'sonra');
    expect(e.lineStyle, DiagramLineStyle.elbow);
    expect((e.arrowStart, e.arrowEnd), (true, false));
    expect(e.headStart, DiagramHead.openDiamond);
    expect(e.dashed, isTrue);
    expect((e.startLabel, e.endLabel), ('1', '0..*'));

    await tapKey(tester, DiagramEditorPage.removeKey);
    await saved(tester);
    expect(
      (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.edges,
      isEmpty,
    );
  });

  testWidgets('multi-select: align, color, duplicate; delete with undo', (
    tester,
  ) async {
    final (_, repo, d) = await openEditor(tester);
    await tapKey(tester, DiagramEditorPage.multiKey);
    await tapCanvas(tester, centerOf(two.nodes.first));
    await tapCanvas(tester, centerOf(two.nodes.last));
    expect(find.text(l10n.diagramSelected(2)), findsOneWidget);

    await tapKey(tester, DiagramEditorPage.alignKey);
    await tapKey(tester, DiagramEditorPage.alignOptionKey('left'));
    await tapKey(tester, DiagramEditorPage.colorKey);
    await tapKey(tester, DiagramEditorPage.colorOptionKey(DiagramColor.teal));
    await saved(tester);
    var doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes.map((n) => n.x), everyElement(0));
    expect(doc.nodes.map((n) => n.color), everyElement(DiagramColor.teal));

    await tapKey(tester, DiagramEditorPage.copyKey);
    await saved(tester);
    doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes, hasLength(4));

    await tapKey(tester, DiagramEditorPage.removeKey);
    expect(find.text(l10n.diagramRemoved), findsOneWidget);
    await saved(tester);
    expect(
      (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.nodes,
      hasLength(2),
    );
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    await saved(tester);
    expect(
      (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc.nodes,
      hasLength(4),
    );
  });

  testWidgets('keyboard: select all, nudge, delete, undo', (tester) async {
    final (_, repo, d) = await openEditor(tester);
    await tapCanvas(tester, centerOf(two.nodes.first));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await saved(tester);
    var doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.node('a')!.x, 16);
    expect(doc.node('b')!.x, 336);

    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    await saved(tester);
    doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes, isEmpty);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    await saved(tester);
    doc = (await tester.runAsync(() => repo.getDiagram(d.id)))!.doc;
    expect(doc.nodes, hasLength(2));
  });

  testWidgets('zoom buttons and fit', (tester) async {
    await openEditor(tester);
    final start = painter(tester).scale;
    await tapKey(tester, DiagramEditorPage.zoomInKey);
    expect(painter(tester).scale, closeTo(start * 1.25, 0.001));
    await tapKey(tester, DiagramEditorPage.zoomOutKey);
    await tapKey(tester, DiagramEditorPage.zoomOutKey);
    expect(painter(tester).scale, closeTo(start, 0.001 + start * 0.25));
    await tapKey(tester, DiagramEditorPage.fitKey);
    expect(painter(tester).scale, closeTo(start, 0.001));
  });

  testWidgets('PNG export, rename, duplicate and delete with undo', (
    tester,
  ) async {
    final (deps, repo, d) = await openEditor(tester);
    await tapKey(tester, DiagramEditorPage.menuKey);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(DiagramEditorPage.exportKey));
      for (var i = 0; i < 100 && deps.exporter.exports.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    final export = deps.exporter.exports.single;
    expect(export.type, ExportFileType.png);
    expect(export.fileName, 'Plan.png');
    expect(export.bytes.sublist(1, 4), 'PNG'.codeUnits);

    await tapKey(tester, DiagramEditorPage.menuKey);
    await tapKey(tester, DiagramEditorPage.renameKey);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'Taşınma');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect((await only(tester, repo)).name, 'Taşınma');

    await tapKey(tester, DiagramEditorPage.menuKey);
    await tapKey(tester, DiagramEditorPage.duplicateKey);
    var all = (await tester.runAsync(repo.getDiagrams))!;
    expect(all, hasLength(2));
    expect(all.map((x) => x.name), contains(l10n.diagramCopyName('Taşınma')));

    await tapKey(tester, DiagramEditorPage.menuKey);
    await tapKey(tester, DiagramEditorPage.deleteKey);
    expect(find.text(l10n.diagramDeleted), findsOneWidget);
    all = (await tester.runAsync(repo.getDiagrams))!;
    expect(all.single.id, d.id);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(repo.getDiagrams), hasLength(2));
  });

  testWidgets('right-click delete in the list, with undo', (tester) async {
    final (_, repo) = await openDiagrams(
      tester,
      seed: (repo) => repo.createDiagram(name: 'P', kind: DiagramKind.board),
    );
    final d = await only(tester, repo);
    await tester.tap(
      find.byKey(DiagramsPage.cardKey(d.id)),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    await tapKey(tester, DiagramsPage.deleteKey);
    expect(await tester.runAsync(repo.getDiagrams), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(repo.getDiagrams), hasLength(1));
  });

  Future<DiagramDoc> stored(
    WidgetTester tester,
    DriftDiagramRepository repo,
    String id,
  ) async {
    await saved(tester);
    return (await tester.runAsync(() => repo.getDiagram(id)))!.doc;
  }

  testWidgets('mind map: a branch is added, named and arranged', (
    tester,
  ) async {
    final (_, repo) = await openDiagrams(tester);
    await tapKey(tester, DiagramsPage.newKey);
    await tapKey(tester, diagramTemplateKey(DiagramKind.mindMap));
    final d = await only(tester, repo);
    expect(d.kind, DiagramKind.mindMap);
    final root = d.doc.nodes.first;
    await tapCanvas(tester, centerOf(root));
    await tapKey(tester, DiagramEditorPage.childKey);
    expect(find.text(l10n.diagramEditText), findsOneWidget);
    await tester.enterText(find.byKey(textInputDialogFieldKey), 'Bütçe');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    final doc = await stored(tester, repo, d.id);
    final branch = doc.nodes.firstWhere((n) => n.text == 'Bütçe');
    expect(doc.parentOf(branch.id), root.id);
    expect(
      branch.x > root.right || branch.right < root.x,
      isTrue,
      reason: 'placed on a side of the main idea',
    );
    // Its sibling via the selection bar.
    expect(find.byKey(DiagramEditorPage.siblingKey), findsOneWidget);
    await tapKey(tester, DiagramEditorPage.siblingKey);
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();
    final after = await stored(tester, repo, d.id);
    expect(after.nodes, hasLength(doc.nodes.length + 1));
    expect(after.parentOf(after.nodes.last.id), root.id);
  });

  testWidgets('arrange lays a tree out top-down', (tester) async {
    final (_, repo, d) = await openEditor(
      tester,
      doc: two.copyWith(
        edges: const [DiagramEdge(id: 'e', from: 'b', to: 'a')],
      ),
    );
    await tapKey(tester, DiagramEditorPage.arrangeKey);
    await tapKey(
      tester,
      DiagramEditorPage.arrangeOptionKey(DiagramLayoutStyle.down),
    );
    final doc = await stored(tester, repo, d.id);
    final a = doc.node('a')!;
    final b = doc.node('b')!;
    expect((b.x, b.y), (320.0, 160.0), reason: 'the root stays');
    expect(a.y, b.bottom + DiagramLayout.levelGap);
    expect(a.centerX, b.centerX);
  });

  testWidgets('group: boxes are selected together; ungroup', (tester) async {
    final (_, repo, d) = await openEditor(tester);
    await tapKey(tester, DiagramEditorPage.multiKey);
    await tapCanvas(tester, centerOf(two.nodes.first));
    await tapCanvas(tester, centerOf(two.nodes.last));
    await tapKey(tester, DiagramEditorPage.groupKey);
    var doc = await stored(tester, repo, d.id);
    expect(doc.nodes.map((n) => n.group).toSet(), hasLength(1));
    expect(doc.nodes.first.group, isNotNull);

    await tapKey(tester, DiagramEditorPage.multiKey);
    await tapCanvas(tester, const Offset(-400, -400));
    await tapCanvas(tester, centerOf(two.nodes.first));
    expect(find.text(l10n.diagramSelected(2)), findsOneWidget);
    await tapKey(tester, DiagramEditorPage.ungroupKey);
    doc = await stored(tester, repo, d.id);
    expect(doc.nodes.map((n) => n.group), everyElement(isNull));
  });

  testWidgets('picture box: pick, replace; the file is kept in sync', (
    tester,
  ) async {
    final (deps, repo, d) = await openEditor(tester);
    deps.covers.nextPick = 'pic1.jpg';
    await tapKey(tester, DiagramEditorPage.addKey);
    await tapKey(tester, DiagramEditorPage.shapeOptionKey(DiagramShape.image));
    var doc = await stored(tester, repo, d.id);
    final picture = doc.nodes.last;
    expect(picture.shape, DiagramShape.image);
    expect(picture.image, 'pic1.jpg');

    deps.covers.nextPick = 'pic2.jpg';
    await tapKey(tester, DiagramEditorPage.imageKey);
    doc = await stored(tester, repo, d.id);
    expect(doc.node(picture.id)!.image, 'pic2.jpg');
    final used = await tester.runAsync(deps.db.usedImageFiles);
    expect(used, contains('pic2.jpg'));

    deps.covers.failPick = true;
    await tapKey(tester, DiagramEditorPage.imageKey);
    expect(find.text(l10n.diagramImageFailed), findsOneWidget);
  });

  testWidgets('SVG and PDF export, print', (tester) async {
    final (deps, _, _) = await openEditor(tester);
    Future<void> menu(Key key, bool Function() done) async {
      await tapKey(tester, DiagramEditorPage.menuKey);
      await tester.runAsync(() async {
        await tester.tap(find.byKey(key));
        for (var i = 0; i < 100 && !done(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      await tester.pumpAndSettle();
    }

    await menu(
      DiagramEditorPage.svgKey,
      () => deps.exporter.exports.isNotEmpty,
    );
    final svg = deps.exporter.exports.single;
    expect(svg.type, ExportFileType.svg);
    expect(svg.fileName, 'Plan.svg');
    expect(utf8.decode(svg.bytes), contains('<svg'));

    await menu(
      DiagramEditorPage.pdfKey,
      () => deps.exporter.exports.length > 1,
    );
    final pdf = deps.exporter.exports.last;
    expect(pdf.type, ExportFileType.pdf);
    expect(ascii.decode(pdf.bytes.sublist(0, 4)), '%PDF');

    await menu(
      DiagramEditorPage.printKey,
      () => deps.printer.printed.isNotEmpty,
    );
    expect(deps.printer.printed.single.name, 'Plan');
  });

  testWidgets('templates come in Everyday and Software groups', (tester) async {
    final (_, repo) = await openDiagrams(tester);
    await tapKey(tester, DiagramsPage.newKey);
    expect(find.text(l10n.diagramTemplatesEveryday), findsOneWidget);
    final software = find.text(l10n.diagramTemplatesSoftware);
    await tester.ensureVisible(software);
    expect(
      tester
          .getTopLeft(find.byKey(diagramTemplateKey(DiagramKind.umlClass)))
          .dy,
      greaterThan(tester.getTopLeft(software).dy),
    );
    expect(
      tester.getTopLeft(find.byKey(diagramTemplateKey(DiagramKind.flow))).dy,
      lessThan(tester.getTopLeft(software).dy),
    );
    await tester.ensureVisible(
      find.byKey(diagramTemplateKey(DiagramKind.umlClass)),
    );
    await tester.pumpAndSettle();
    await tapKey(tester, diagramTemplateKey(DiagramKind.umlClass));
    final d = await only(tester, repo);
    expect(
      d.doc.nodes.map((n) => n.shape),
      everyElement(DiagramShape.classBox),
    );
    expect(
      d.doc.edges.map((e) => e.headEnd),
      everyElement(DiagramHead.triangle),
    );
  });

  testWidgets('presentation: frames shown one by one; PDF has a page each', (
    tester,
  ) async {
    final (deps, repo) = await openDiagrams(tester);
    await tapKey(tester, DiagramsPage.newKey);
    await tester.ensureVisible(
      find.byKey(diagramTemplateKey(DiagramKind.presentation)),
    );
    await tester.pumpAndSettle();
    await tapKey(tester, diagramTemplateKey(DiagramKind.presentation));
    final d = await only(tester, repo);
    expect(
      d.doc.nodes.where((n) => n.shape == DiagramShape.frame),
      hasLength(3),
    );

    await tapKey(tester, DiagramEditorPage.presentKey);
    expect(find.byType(DiagramPresentationPage), findsOneWidget);
    expect(find.text(l10n.diagramPresentPage(1, 3)), findsOneWidget);
    await tapKey(tester, DiagramPresentationPage.nextKey);
    expect(find.text(l10n.diagramPresentPage(2, 3)), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text(l10n.diagramPresentPage(3, 3)), findsOneWidget);
    await tapKey(tester, DiagramPresentationPage.previousKey);
    expect(find.text(l10n.diagramPresentPage(2, 3)), findsOneWidget);
    await tapKey(tester, DiagramPresentationPage.closeKey);
    expect(find.byType(DiagramPresentationPage), findsNothing);

    await tapKey(tester, DiagramEditorPage.menuKey);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(DiagramEditorPage.pdfKey));
      for (var i = 0; i < 200 && deps.exporter.exports.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    final pdf = latin1.decode(deps.exporter.exports.single.bytes);
    expect(RegExp(r'/Type\s*/Page\b').allMatches(pdf), hasLength(3));
  });

  testWidgets('a frame carries its boxes; "no color" clears the color', (
    tester,
  ) async {
    const doc = DiagramDoc(
      nodes: [
        DiagramNode(
          id: 'f',
          shape: DiagramShape.frame,
          x: 0,
          y: 0,
          width: 640,
          height: 360,
          text: 'Sayfa',
        ),
        DiagramNode(
          id: 'in',
          shape: DiagramShape.rounded,
          x: 64,
          y: 96,
          width: 160,
          height: 80,
          color: DiagramColor.pink,
        ),
      ],
    );
    final (_, repo, d) = await openEditor(tester, doc: doc);
    // The inside of a frame is free canvas: a tap there selects nothing.
    await tapCanvas(tester, const Offset(500, 300));
    expect(find.byKey(DiagramEditorPage.removeKey), findsNothing);

    final scale = painter(tester).scale;
    await tester.dragFrom(
      at(tester, const Offset(300, 12)),
      Offset(0, 64 * scale),
    );
    await tester.pumpAndSettle();
    var stored0 = await stored(tester, repo, d.id);
    expect(stored0.node('f')!.y, 64);
    expect(stored0.node('in')!.y, 160);

    await tapCanvas(tester, const Offset(144, 200));
    await tapKey(tester, DiagramEditorPage.colorKey);
    await tapKey(tester, DiagramEditorPage.colorOptionKey(null));
    stored0 = await stored(tester, repo, d.id);
    expect(stored0.node('in')!.color, isNull);
  });
}
