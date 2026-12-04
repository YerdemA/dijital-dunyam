import 'dart:ui';

import 'package:dijital_dunyam/core/l10n/l10n.dart';

/// The app's language choice. Stored by name: never rename values.
enum AppLanguage {
  /// Follows the device (English devices get English, all others Turkish).
  system,
  tr,
  en;

  static AppLanguage parse(String? name) =>
      values.asNameMap()[name] ?? AppLanguage.system;

  /// The locale forced by this choice; `null` follows the device.
  Locale? get locale => switch (this) {
    AppLanguage.system => null,
    AppLanguage.tr => const Locale('tr'),
    AppLanguage.en => const Locale('en'),
  };
}

/// Locale of texts made outside widgets (notifications, tray menu, widget
/// data). Set from the language choice; background isolates follow the
/// device.
abstract final class AppLocales {
  static const Locale fallback = Locale('tr');

  /// A supported locale for [device] (its language, else Turkish).
  static Locale resolve(Locale? device) {
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == device?.languageCode) return supported;
    }
    return fallback;
  }

  static Locale current = resolve(PlatformDispatcher.instance.locale);

  /// Applies [language] to [current]; [device] is the device's language.
  static void use(AppLanguage language, {required Locale device}) =>
      current = language.locale ?? resolve(device);
}
