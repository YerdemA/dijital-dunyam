import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tasks_providers.g.dart';

@Riverpod(keepAlive: true)
TaskRepository taskRepository(Ref ref) =>
    DriftTaskRepository(ref.watch(appDatabaseProvider));
