import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';

/// One-time device-local facts. Stored by name — never rename values.
enum SettingsFlag {
  /// The first-launch introduction was finished or skipped.
  onboardingDone,

  /// The notification permission was asked for after the first reminder.
  notificationPromptShown,
}

/// Device-local preferences (not synced to the cloud).
abstract interface class SettingsRepository {
  /// Stored appearance; missing or unknown values fall back to defaults.
  Future<AppearanceSettings> loadAppearance();

  Future<void> saveAppearance(AppearanceSettings settings);

  /// Whether [flag] was set; `false` when never stored.
  Future<bool> loadFlag(SettingsFlag flag);

  Future<void> saveFlag(SettingsFlag flag, {bool value = true});
}
