import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/diagrams/data/drift_diagram_repository.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'diagrams_providers.g.dart';

@Riverpod(keepAlive: true)
DiagramRepository diagramRepository(Ref ref) =>
    DriftDiagramRepository(ref.watch(appDatabaseProvider));
