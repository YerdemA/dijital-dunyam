import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';

class DriftSettingsRepository implements SettingsRepository {
  new(this._db);

  final AppDatabase _db;

  static const String styleKey = 'appearance.style';
  static const String modeKey = 'appearance.mode';
  static const String hiddenPhoneCalendarsKey = 'deviceCalendar.hidden';
  static const String religiousDaysKey = 'holidays.religious';
  static const String calendarModeKey = 'calendar.mode';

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
  Future<String?> loadReligiousDays() async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(religiousDaysKey))).getSingleOrNull())?.value;

  @override
  Future<void> saveReligiousDays(String json) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: religiousDaysKey, value: json),
      );
}
