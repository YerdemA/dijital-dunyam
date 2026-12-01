import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'database_providers.g.dart';

@Riverpod(keepAlive: true)
AppDatabase appDatabase(Ref ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
}

@Riverpod(keepAlive: true)
ReminderRepository reminderRepository(Ref ref) =>
    DriftReminderRepository(ref.watch(appDatabaseProvider));
