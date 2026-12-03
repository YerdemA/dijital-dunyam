import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/backup/data/drift_backup_repository.dart';
import 'package:dijital_dunyam/features/backup/domain/backup.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'backup_providers.g.dart';

@Riverpod(keepAlive: true)
BackupRepository backupRepository(Ref ref) => DriftBackupRepository(
  ref.watch(appDatabaseProvider),
  ref.watch(coverStoreProvider),
);
