import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';

/// User diagrams. Results are filtered `deletedAt IS NULL`.
abstract interface class DiagramRepository {
  /// Most recently changed first.
  Stream<List<Diagram>> watchDiagrams();

  Future<List<Diagram>> getDiagrams();

  Stream<Diagram?> watchDiagram(String id);

  Future<Diagram?> getDiagram(String id);

  /// Diagrams whose name or any box text / arrow label matches every term
  /// of [query]; empty for a blank query.
  Stream<List<Diagram>> searchDiagrams(String query);

  /// Throws [ArgumentError] for a blank name.
  Future<Diagram> createDiagram({
    required String name,
    required DiagramKind kind,
    DiagramDoc doc = const DiagramDoc(),
  });

  /// Throws [ArgumentError] for a blank name.
  Future<void> renameDiagram(String id, String name);

  /// Stores the boxes and arrows (the editor saves while you work).
  Future<void> saveDoc(String id, DiagramDoc doc);

  Future<Diagram> duplicateDiagram(String id, {required String name});

  Future<void> deleteDiagram(String id);

  Future<void> restoreDiagram(String id);
}
