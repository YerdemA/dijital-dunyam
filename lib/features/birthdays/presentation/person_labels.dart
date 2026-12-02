import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:intl/intl.dart';

/// Localized texts of birthdays.
abstract final class PersonLabels {
  /// "Bugün", "Yarın", "12 gün sonra".
  static String countdown(AppLocalizations l10n, int days) => switch (days) {
    0 => l10n.birthdayToday,
    1 => l10n.birthdayTomorrow,
    _ => l10n.birthdayInDays(days),
  };

  /// "10 Aralık · 36 yaşına girecek" (just the date without a birth year).
  static String upcoming(
    AppLocalizations l10n,
    Person person,
    DateTime date, {
    required bool today,
  }) {
    final dateText = DateFormat.MMMMd(l10n.localeName)
        .format(DateTime(date.year, date.month, date.day));
    final age = Birthdays.ageOn(person, date);
    if (age == null) return dateText;
    return l10n.personSubtitle(
      dateText,
      today ? l10n.personTurnsAgeToday(age) : l10n.personTurnsAge(age),
    );
  }

  /// Month names, January first.
  static List<String> months(AppLocalizations l10n) {
    final format = DateFormat.MMMM(l10n.localeName);
    return [for (var m = 1; m <= 12; m++) format.format(DateTime(2024, m))];
  }
}
