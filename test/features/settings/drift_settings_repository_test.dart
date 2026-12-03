import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/settings/data/drift_settings_repository.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftSettingsRepository repo;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftSettingsRepository(db);
  });

  tearDown(() => db.close());

  Future<void> putRaw(String name, String value) => db
      .into(db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: name, value: value),
      );

  test('empty table gives the defaults', () async {
    expect(await repo.loadAppearance(), AppearanceSettings.defaults);
  });

  test('save then load round-trips', () async {
    const settings = AppearanceSettings(
      style: AppThemeStyle.warm,
      mode: AppThemeMode.light,
    );
    await repo.saveAppearance(settings);
    expect(await repo.loadAppearance(), settings);
  });

  test('saving again overwrites (one row per key)', () async {
    await repo.saveAppearance(
      const AppearanceSettings(style: AppThemeStyle.luxe),
    );
    await repo.saveAppearance(
      const AppearanceSettings(mode: AppThemeMode.dark),
    );
    expect(
      await repo.loadAppearance(),
      const AppearanceSettings(mode: AppThemeMode.dark),
    );
    expect(await db.select(db.appSettings).get(), hasLength(2));
  });

  test('unknown stored values fall back instead of crashing', () async {
    await putRaw(DriftSettingsRepository.styleKey, 'neon');
    await putRaw(DriftSettingsRepository.modeKey, 'sepia');
    expect(await repo.loadAppearance(), AppearanceSettings.defaults);
  });

  test("a missing mode falls back to the style's preferred mode", () async {
    await putRaw(DriftSettingsRepository.styleKey, AppThemeStyle.luxe.name);
    expect(
      await repo.loadAppearance(),
      const AppearanceSettings(
        style: AppThemeStyle.luxe,
        mode: AppThemeMode.dark,
      ),
    );
  });

  test('flags: false until saved, then stored per flag', () async {
    expect(await repo.loadFlag(SettingsFlag.onboardingDone), isFalse);
    await repo.saveFlag(SettingsFlag.onboardingDone);
    expect(await repo.loadFlag(SettingsFlag.onboardingDone), isTrue);
    expect(await repo.loadFlag(SettingsFlag.notificationPromptShown), isFalse);
    await repo.saveFlag(SettingsFlag.onboardingDone, value: false);
    expect(await repo.loadFlag(SettingsFlag.onboardingDone), isFalse);
  });

  test('hidden phone calendars: empty until saved, then stored', () async {
    expect(await repo.loadHiddenPhoneCalendars(), isEmpty);
    await repo.saveHiddenPhoneCalendars({'9', '4'});
    expect(await repo.loadHiddenPhoneCalendars(), {'4', '9'});
    await repo.saveHiddenPhoneCalendars({});
    expect(await repo.loadHiddenPhoneCalendars(), isEmpty);
    await putRaw(DriftSettingsRepository.hiddenPhoneCalendarsKey, 'bozuk');
    expect(await repo.loadHiddenPhoneCalendars(), isEmpty);
  });
}
