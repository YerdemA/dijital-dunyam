import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/tables/data/drift_grid_repository.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tables_providers.g.dart';

@Riverpod(keepAlive: true)
GridRepository gridRepository(Ref ref) =>
    DriftGridRepository(ref.watch(appDatabaseProvider));
