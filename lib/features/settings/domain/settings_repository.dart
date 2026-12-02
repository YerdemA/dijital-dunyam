import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';

/// Device-local preferences (not synced to the cloud).
abstract interface class SettingsRepository {
  /// Stored appearance; missing or unknown values fall back to defaults.
  Future<AppearanceSettings> loadAppearance();

  Future<void> saveAppearance(AppearanceSettings settings);
}
