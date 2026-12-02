import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/settings/data/drift_settings_repository.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_providers.g.dart';

@Riverpod(keepAlive: true)
SettingsRepository settingsRepository(Ref ref) =>
    DriftSettingsRepository(ref.watch(appDatabaseProvider));
