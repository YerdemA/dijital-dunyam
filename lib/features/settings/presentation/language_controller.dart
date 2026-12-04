import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'language_controller.g.dart';

/// The chosen language; `main` awaits [load] before the first frame.
@Riverpod(keepAlive: true)
class LanguageController extends _$LanguageController {
  @override
  AppLanguage build() => AppLanguage.system;

  static Locale get _device =>
      WidgetsBinding.instance.platformDispatcher.locale;

  Future<void> load() async {
    try {
      state = AppLanguage.parse(
        await ref.read(settingsRepositoryProvider).loadLanguage(),
      );
    } on Object catch (e) {
      debugPrint('Loading the language failed: $e');
    }
    AppLocales.use(state, device: _device);
  }

  Future<void> set(AppLanguage language) async {
    if (language == state) return;
    state = language;
    AppLocales.use(language, device: _device);
    try {
      await ref.read(settingsRepositoryProvider).saveLanguage(language.name);
    } on Object catch (e) {
      debugPrint('Saving the language failed: $e');
    }
  }
}
