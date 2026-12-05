import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';

/// One-time device-local facts. Stored by name — never rename values.
enum SettingsFlag {
  /// The first-launch introduction was finished or skipped.
  onboardingDone,

  /// The notification permission was asked for after the first reminder.
  notificationPromptShown,

  /// The user answered "show the phone's calendar here?" (either way).
  deviceCalendarAsked,

  /// Phone calendar events are shown in the calendar (Android).
  deviceCalendarShown,

  /// Public holidays are not shown (shown by default).
  officialHolidaysHidden,

  /// Religious days are not shown (shown by default).
  religiousDaysHidden,

  /// Windows: closing the window quits the app (by default it stays in the
  /// notification area so reminders keep being planned).
  closeQuitsApp,
}

/// Device-local preferences (not synced to the cloud).
abstract interface class SettingsRepository {
  /// Stored appearance; missing or unknown values fall back to defaults.
  Future<AppearanceSettings> loadAppearance();

  Future<void> saveAppearance(AppearanceSettings settings);

  /// Whether [flag] was set; `false` when never stored.
  Future<bool> loadFlag(SettingsFlag flag);

  Future<void> saveFlag(SettingsFlag flag, {bool value = true});

  /// Phone calendars the user turned off (phone calendar ids); new ones
  /// are shown.
  Future<Set<String>> loadHiddenPhoneCalendars();

  Future<void> saveHiddenPhoneCalendars(Set<String> ids);

  /// A newer religious days list downloaded earlier (JSON), or `null`.
  Future<String?> loadReligiousDays();

  Future<void> saveReligiousDays(String json);

  /// Last chosen calendar view (`month`, `week`, `day`), or `null`.
  Future<String?> loadCalendarMode();

  Future<void> saveCalendarMode(String mode);

  /// The last version whose "what's new" notes were shown, or `null`.
  Future<String?> loadSeenVersion();

  Future<void> saveSeenVersion(String version);

  /// The chosen language (`AppLanguage` name), or `null`.
  Future<String?> loadLanguage();

  Future<void> saveLanguage(String language);

  /// The app lock; [AppLockSettings.off] when never set or unreadable.
  Future<AppLockSettings> loadAppLock();

  Future<void> saveAppLock(AppLockSettings settings);
}
