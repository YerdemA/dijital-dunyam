import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/diagrams/data/drift_diagram_repository.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftDiagramRepository repo;
  final t0 = DateTime.utc(2026, 12, 5, 9);
  final t1 = DateTime.utc(2026, 12, 5, 10);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftDiagramRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(DateTime time, Future<T> Function() body) =>
      withClock(Clock.fixed(time), body);

  const doc = DiagramDoc(
    nodes: [
      DiagramNode(
        id: 'a',
        shape: DiagramShape.rounded,
        x: 0,
        y: 0,
        width: 160,
        height: 80,
        text: 'Kutuları topla',
      ),
      DiagramNode(
        id: 'b',
        shape: DiagramShape.rounded,
        x: 240,
        y: 0,
        width: 160,
        height: 80,
        text: 'Nakliyeci',
      ),
    ],
    edges: [DiagramEdge(id: 'e', from: 'a', to: 'b', label: 'sonra')],
  );

  test('create round-trips the document; blank names are refused', () async {
    final d = await at(
      t0,
      () => repo.createDiagram(
        name: ' Taşınma ',
        kind: DiagramKind.steps,
        doc: doc,
      ),
    );
    expect(d.name, 'Taşınma');
    expect(d.kind, DiagramKind.steps);
    expect(d.doc, doc);
    expect((d.createdAt, d.updatedAt), (t0, t0));
    expect(await repo.getDiagram(d.id), d);
    expect(await repo.getDiagrams(), [d]);
    expect(
      () => repo.createDiagram(name: '  ', kind: DiagramKind.blank),
      throwsArgumentError,
    );
  });

  test('save, rename and search over box texts and labels', () async {
    final d = await repo.createDiagram(name: 'Plan', kind: DiagramKind.blank);
    expect(await repo.searchDiagrams('nakliyeci').first, isEmpty);
    await at(t1, () => repo.saveDoc(d.id, doc));
    final saved = (await repo.getDiagram(d.id))!;
    expect(saved.doc, doc);
    expect(saved.updatedAt, t1);
    expect(await repo.searchDiagrams('nakliyeci').first, hasLength(1));
    expect(await repo.searchDiagrams('sonra').first, hasLength(1));
    await repo.renameDiagram(d.id, 'Taşınma');
    expect(await repo.searchDiagrams('tasinma').first, hasLength(1));
    expect(await repo.searchDiagrams('nakliyeci').first, hasLength(1));
    expect(await repo.searchDiagrams('').first, isEmpty);
  });

  test('saving the same document is not an edit', () async {
    final d = await at(
      t0,
      () => repo.createDiagram(name: 'P', kind: DiagramKind.blank, doc: doc),
    );
    await at(t1, () => repo.saveDoc(d.id, doc));
    expect((await repo.getDiagram(d.id))!.updatedAt, t0);
  });

  test('duplicate, delete and restore; edits mark the row dirty', () async {
    final d = await repo.createDiagram(
      name: 'P',
      kind: DiagramKind.flow,
      doc: doc,
    );
    final copy = await repo.duplicateDiagram(d.id, name: 'P (kopya)');
    expect(copy.id, isNot(d.id));
    expect((copy.kind, copy.doc), (DiagramKind.flow, doc));

    await (db.update(db.diagrams)..where((r) => r.id.equals(d.id))).write(
      const DiagramsCompanion(isDirty: Value(false)),
    );
    await repo.deleteDiagram(d.id);
    final row = await (db.select(
      db.diagrams,
    )..where((r) => r.id.equals(d.id))).getSingle();
    expect(row.isDirty, isTrue);
    expect(await repo.getDiagram(d.id), isNull);
    expect(await repo.getDiagrams(), [copy]);
    await repo.restoreDiagram(d.id);
    expect(await repo.getDiagrams(), hasLength(2));
  });

  test('an unknown kind from a newer app opens as blank', () async {
    final d = await repo.createDiagram(name: 'P', kind: DiagramKind.board);
    await (db.update(db.diagrams)..where((r) => r.id.equals(d.id))).write(
      const DiagramsCompanion(kind: Value('timeline')),
    );
    expect((await repo.getDiagram(d.id))!.kind, DiagramKind.blank);
  });
}
