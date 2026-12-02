import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'routines_providers.g.dart';

@Riverpod(keepAlive: true)
RoutineRepository routineRepository(Ref ref) =>
    DriftRoutineRepository(ref.watch(appDatabaseProvider));
