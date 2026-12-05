import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

class _FailingSettingsRepository implements SettingsRepository {
  @override
  Future<AppearanceSettings> loadAppearance() => throw StateError('db');

  @override
  Future<void> saveAppearance(AppearanceSettings settings) =>
      throw StateError('db');

  @override
  Future<bool> loadFlag(SettingsFlag flag) => throw StateError('db');

  @override
  Future<void> saveFlag(SettingsFlag flag, {bool value = true}) =>
      throw StateError('db');

  @override
  Future<Set<String>> loadHiddenPhoneCalendars() => throw StateError('db');

  @override
  Future<void> saveHiddenPhoneCalendars(Set<String> ids) =>
      throw StateError('db');

  @override
  Future<String?> loadReligiousDays() => throw StateError('db');

  @override
  Future<void> saveReligiousDays(String json) => throw StateError('db');

  @override
  Future<String?> loadCalendarMode() => throw StateError('db');

  @override
  Future<String?> loadSeenVersion() => throw StateError('db');

  @override
  Future<void> saveSeenVersion(String version) => throw StateError('db');

  @override
  Future<String?> loadLanguage() => throw StateError('db');

  @override
  Future<void> saveLanguage(String language) => throw StateError('db');

  @override
  Future<AppLockSettings> loadAppLock() => throw StateError('db');

  @override
  Future<void> saveAppLock(AppLockSettings settings) => throw StateError('db');

  @override
  Future<void> saveCalendarMode(String mode) => throw StateError('db');
}

void main() {
  ProviderContainer containerWith(SettingsRepository repo) {
    final c = ProviderContainer(
      overrides: [settingsRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('starts at defaults and load() applies the stored value', () async {
    final repo = InMemorySettingsRepository(
      appearance: const AppearanceSettings(style: AppThemeStyle.warm),
    );
    final c = containerWith(repo);
    expect(c.read(appearanceControllerProvider), AppearanceSettings.defaults);

    await c.read(appearanceControllerProvider.notifier).load();
    expect(c.read(appearanceControllerProvider).style, AppThemeStyle.warm);
  });

  test('setStyle persists; luxe switches to dark, others to system', () async {
    final repo = InMemorySettingsRepository();
    final c = containerWith(repo);
    final controller = c.read(appearanceControllerProvider.notifier);

    await controller.setStyle(AppThemeStyle.luxe);
    expect(
      c.read(appearanceControllerProvider),
      const AppearanceSettings(
        style: AppThemeStyle.luxe,
        mode: AppThemeMode.dark,
      ),
    );

    await controller.setMode(AppThemeMode.light);
    expect(c.read(appearanceControllerProvider).mode, AppThemeMode.light);

    await controller.setStyle(AppThemeStyle.warm);
    expect(
      c.read(appearanceControllerProvider),
      const AppearanceSettings(style: AppThemeStyle.warm),
    );
    expect(repo.saved, hasLength(3));
    expect(repo.appearance, c.read(appearanceControllerProvider));
  });

  test('re-selecting the current value does not write', () async {
    final repo = InMemorySettingsRepository();
    final c = containerWith(repo);
    await c
        .read(appearanceControllerProvider.notifier)
        .setStyle(AppThemeStyle.calm);
    expect(repo.saved, isEmpty);
  });

  test('storage failures keep the app usable', () async {
    final c = containerWith(_FailingSettingsRepository());
    final controller = c.read(appearanceControllerProvider.notifier);

    await controller.load();
    expect(c.read(appearanceControllerProvider), AppearanceSettings.defaults);

    await controller.setStyle(AppThemeStyle.warm);
    expect(c.read(appearanceControllerProvider).style, AppThemeStyle.warm);
  });
}
