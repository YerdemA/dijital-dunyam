import 'package:dijital_dunyam/features/diagrams/data/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'diagrams_providers.g.dart';

/// Every diagram, most recently changed first.
@riverpod
Stream<List<Diagram>> diagrams(Ref ref) =>
    ref.watch(diagramRepositoryProvider).watchDiagrams();

/// One diagram (`null` once deleted).
@riverpod
Stream<Diagram?> diagram(Ref ref, String id) =>
    ref.watch(diagramRepositoryProvider).watchDiagram(id);
