import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_repository.dart';
import 'package:drift/drift.dart';

/// [DiagramRepository] on Drift: one row per diagram, its boxes and arrows
/// as one JSON document.
class DriftDiagramRepository implements DiagramRepository {
  new(this._db);

  final AppDatabase _db;

  $DiagramsTable get _diagrams => _db.diagrams;

  SimpleSelectStatement<$DiagramsTable, DiagramRow> _alive() =>
      _db.select(_diagrams)
        ..where((d) => d.deletedAt.isNull() & _db.inActiveProject(d.projectId))
        ..orderBy([
          (d) => OrderingTerm.desc(d.updatedAt),
          (d) => OrderingTerm.asc(d.id),
        ]);

  SimpleSelectStatement<$DiagramsTable, DiagramRow> _byId(String id) =>
      _db.select(_diagrams)..where(
        (d) =>
            d.id.equals(id) &
            d.deletedAt.isNull() &
            _db.inActiveProject(d.projectId),
      );

  @override
  Stream<List<Diagram>> watchDiagrams() =>
      _alive().watch().map((rows) => rows.map(_toDiagram).toList());

  @override
  Future<List<Diagram>> getDiagrams() async =>
      (await _alive().get()).map(_toDiagram).toList();

  @override
  Stream<Diagram?> watchDiagram(String id) =>
      _byId(id)
          .watchSingleOrNull()
          .map((row) => row == null ? null : _toDiagram(row));

  @override
  Future<Diagram?> getDiagram(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : _toDiagram(row);
  }

  @override
  Stream<List<Diagram>> searchDiagrams(String query) {
    final where = searchFilter(_diagrams.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_alive()..where((_) => where)).watch().map(
      (rows) => rows.map(_toDiagram).toList(),
    );
  }

  @override
  Future<Diagram> createDiagram({
    required String name,
    required DiagramKind kind,
    DiagramDoc doc = const DiagramDoc(),
  }) async {
    final trimmed = _checkName(name);
    final now = nowUtc();
    final row = await _db
        .into(_diagrams)
        .insertReturning(
          DiagramsCompanion.insert(
            name: trimmed,
            kind: Value(kind.name),
            document: Value(DiagramCodec.encode(doc)),
            searchText: Value(_search(trimmed, doc)),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toDiagram(row);
  }

  @override
  Future<void> renameDiagram(String id, String name) =>
      _db.transaction(() async {
        final trimmed = _checkName(name);
        final current = await _byId(id).getSingleOrNull();
        if (current == null) return;
        await _touch(
          id,
          DiagramsCompanion(
            name: Value(trimmed),
            searchText: Value(
              _search(trimmed, DiagramCodec.decode(current.document)),
            ),
          ),
        );
      });

  @override
  Future<void> saveDoc(String id, DiagramDoc doc) => _db.transaction(() async {
    final current = await _byId(id).getSingleOrNull();
    if (current == null) return;
    final json = DiagramCodec.encode(doc);
    if (json == current.document) return;
    await _touch(
      id,
      DiagramsCompanion(
        document: Value(json),
        searchText: Value(_search(current.name, doc)),
      ),
    );
  });

  @override
  Future<Diagram> duplicateDiagram(String id, {required String name}) async {
    final source = await getDiagram(id);
    if (source == null) throw StateError('No diagram $id');
    return await createDiagram(name: name, kind: source.kind, doc: source.doc);
  }

  @override
  Future<void> deleteDiagram(String id) =>
      _touch(id, DiagramsCompanion(deletedAt: Value(nowUtc())));

  @override
  Future<void> restoreDiagram(String id) =>
      _touch(id, const DiagramsCompanion(deletedAt: Value(null)));

  Future<void> _touch(String id, DiagramsCompanion changes) async {
    final update = _db.update(_diagrams)..where((d) => d.id.equals(id));
    await update.write(
      changes.copyWith(updatedAt: Value(nowUtc()), isDirty: const Value(true)),
    );
  }

  static String _checkName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name', 'blank');
    return trimmed.length <= DiagramLimits.maxName
        ? trimmed
        : trimmed.substring(0, DiagramLimits.maxName);
  }

  static String _search(String name, DiagramDoc doc) => SearchText.of([
    name,
    for (final n in doc.nodes) n.text,
    for (final e in doc.edges) e.label,
  ]);

  static Diagram _toDiagram(DiagramRow row) => Diagram(
    id: row.id,
    name: row.name,
    kind: DiagramKind.values.asNameMap()[row.kind] ?? DiagramKind.blank,
    doc: DiagramCodec.decode(row.document),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
