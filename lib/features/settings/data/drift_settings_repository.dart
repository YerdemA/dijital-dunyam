import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/foundation.dart';

class DriftSettingsRepository implements SettingsRepository {
  new(this._db);

  final AppDatabase _db;

  static const String styleKey = 'appearance.style';
  static const String modeKey = 'appearance.mode';
  static const String hiddenPhoneCalendarsKey = 'deviceCalendar.hidden';
  static const String religiousDaysKey = 'holidays.religious';
  static const String calendarModeKey = 'calendar.mode';
  static const String languageKey = 'app.language';
  static const String seenVersionKey = 'whatsNew.seen';

  /// The app lock as one JSON value (device only: app settings are not
  /// synced or backed up).
  static const String appLockKey = 'appLock';

  /// Storage name of a flag: `flag.onboardingDone`.
  static String flagKey(SettingsFlag flag) => 'flag.${flag.name}';

  @override
  Future<AppearanceSettings> loadAppearance() async {
    final rows = await (_db.select(
      _db.appSettings,
    )..where((s) => s.name.isIn([styleKey, modeKey]))).get();
    final values = {for (final r in rows) r.name: r.value};
    final style = AppThemeStyle.parse(values[styleKey]);
    return AppearanceSettings(
      style: style,
      mode: AppThemeMode.parse(
        values[modeKey],
        fallback: AppearanceSettings.preferredModeFor(style),
      ),
    );
  }

  @override
  Future<void> saveAppearance(AppearanceSettings settings) => _db.batch((b) {
    b.insertAllOnConflictUpdate(_db.appSettings, [
      AppSettingsCompanion.insert(name: styleKey, value: settings.style.name),
      AppSettingsCompanion.insert(name: modeKey, value: settings.mode.name),
    ]);
  });

  @override
  Future<bool> loadFlag(SettingsFlag flag) async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.name.equals(flagKey(flag)))).getSingleOrNull();
    return row?.value == 'true';
  }

  @override
  Future<void> saveFlag(SettingsFlag flag, {bool value = true}) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: flagKey(flag), value: '$value'),
      );

  @override
  Future<Set<String>> loadHiddenPhoneCalendars() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.name.equals(hiddenPhoneCalendarsKey))).getSingleOrNull();
    if (row == null) return const {};
    try {
      final list = jsonDecode(row.value);
      return {if (list is List) ...list.whereType<String>()};
    } on FormatException {
      return const {};
    }
  }

  @override
  Future<void> saveHiddenPhoneCalendars(Set<String> ids) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          name: hiddenPhoneCalendarsKey,
          value: jsonEncode([...ids]..sort()),
        ),
      );

  @override
  Future<String?> loadCalendarMode() async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(calendarModeKey))).getSingleOrNull())?.value;

  @override
  Future<void> saveCalendarMode(String mode) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: calendarModeKey, value: mode),
      );

  @override
  Future<String?> loadSeenVersion() async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(seenVersionKey))).getSingleOrNull())?.value;

  @override
  Future<void> saveSeenVersion(String version) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: seenVersionKey, value: version),
      );

  @override
  Future<String?> loadLanguage() async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(languageKey))).getSingleOrNull())?.value;

  @override
  Future<void> saveLanguage(String language) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: languageKey, value: language),
      );

  @override
  Future<String?> loadReligiousDays() async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(religiousDaysKey))).getSingleOrNull())?.value;

  @override
  Future<void> saveReligiousDays(String json) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: religiousDaysKey, value: json),
      );

  @override
  Future<AppLockSettings> loadAppLock() async {
    final row = await (_db.select(
      _db.appSettings,
    )..where((s) => s.name.equals(appLockKey))).getSingleOrNull();
    if (row == null) return AppLockSettings.off;
    try {
      final map = jsonDecode(row.value);
      if (map is! Map<String, dynamic>) return AppLockSettings.off;
      final pin = map['pin'];
      final until = map['blockedUntil'];
      final enabled = map['enabled'] == true && pin is String;
      return AppLockSettings(
        enabled: enabled,
        pinHash: pin is String ? pin : null,
        biometrics: map['biometrics'] == true,
        timeout: AppLockTimeout.parse(map['timeout'] as String?),
        failures: map['failures'] is int ? map['failures'] as int : 0,
        blockedUntil: until is String ? DateTime.tryParse(until) : null,
      );
    } on Object catch (e) {
      debugPrint('Reading the app lock failed: $e');
      return AppLockSettings.off;
    }
  }

  @override
  Future<void> saveAppLock(AppLockSettings settings) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(
          name: appLockKey,
          value: jsonEncode({
            'enabled': settings.enabled,
            'pin': ?settings.pinHash,
            'biometrics': settings.biometrics,
            'timeout': settings.timeout.name,
            'failures': settings.failures,
            if (settings.blockedUntil case final until?)
              'blockedUntil': until.toUtc().toIso8601String(),
          }),
        ),
      );
}
