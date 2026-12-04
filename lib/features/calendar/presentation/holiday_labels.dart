import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:material_ui/material_ui.dart';

abstract final class HolidayLabels {
  static String kind(AppLocalizations l10n, HolidayKind kind) => switch (kind) {
    HolidayKind.newYear => l10n.holidayNewYear,
    HolidayKind.sovereignty => l10n.holidaySovereignty,
    HolidayKind.labour => l10n.holidayLabour,
    HolidayKind.youth => l10n.holidayYouth,
    HolidayKind.democracy => l10n.holidayDemocracy,
    HolidayKind.victory => l10n.holidayVictory,
    HolidayKind.republicEve => l10n.holidayRepublicEve,
    HolidayKind.republic => l10n.holidayRepublic,
    HolidayKind.ramadanFeastEve => l10n.holidayRamadanFeastEve,
    HolidayKind.ramadanFeast => l10n.holidayRamadanFeast,
    HolidayKind.sacrificeFeastEve => l10n.holidaySacrificeFeastEve,
    HolidayKind.sacrificeFeast => l10n.holidaySacrificeFeast,
    HolidayKind.threeMonths => l10n.holidayThreeMonths,
    HolidayKind.regaip => l10n.holidayRegaip,
    HolidayKind.mirac => l10n.holidayMirac,
    HolidayKind.berat => l10n.holidayBerat,
    HolidayKind.ramadanStart => l10n.holidayRamadanStart,
    HolidayKind.kadir => l10n.holidayKadir,
    HolidayKind.hijriNewYear => l10n.holidayHijriNewYear,
    HolidayKind.ashura => l10n.holidayAshura,
    HolidayKind.mevlid => l10n.holidayMevlid,
  };

  /// "Kurban Bayramı, 2. gün" for feast days.
  static String name(AppLocalizations l10n, Holiday h) => h.length > 1
      ? l10n.holidayFeastDay(kind(l10n, h.kind), h.day)
      : kind(l10n, h.kind);

  static String detail(AppLocalizations l10n, Holiday h) => switch (h.dayOff) {
    DayOff.full => l10n.holidayOff,
    DayOff.half => l10n.holidayHalfDay,
    DayOff.none when h.kind.isNight => l10n.holidayNight,
    DayOff.none => l10n.holidayReligious,
  };

  static IconData icon(Holiday h) => h.kind.isReligious
      ? (h.kind.isNight ? Icons.nights_stay_outlined : Icons.mosque_outlined)
      : Icons.flag_outlined;

  /// Days off in the "holiday" color, other religious days in a quieter one.
  static Color color(BuildContext context, Holiday h) => h.dayOff == DayOff.none
      ? context.colorScheme.tertiary
      : context.colorScheme.error;
}

/// A holiday row in the agenda and the holidays page.
class HolidayTile extends StatelessWidget {
  const new({required this.holiday, this.subtitle, super.key});

  final Holiday holiday;

  /// Replaces the day-off detail (the holidays page shows the date).
  final String? subtitle;

  static ValueKey<String> keyOf(Holiday h) => ValueKey(
    'holiday.${h.kind.name}.${h.date.toIso8601String().substring(0, 10)}',
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListTile(
      key: keyOf(holiday),
      leading: Icon(
        HolidayLabels.icon(holiday),
        color: HolidayLabels.color(context, holiday),
      ),
      minLeadingWidth: AppSizes.iconMd,
      title: Text(
        HolidayLabels.name(l10n, holiday),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(subtitle ?? HolidayLabels.detail(l10n, holiday)),
    );
  }
}
