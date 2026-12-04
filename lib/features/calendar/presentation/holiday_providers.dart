import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/features/calendar/data/religious_days_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'holiday_providers.g.dart';

/// The bundled list (Diyanet, several years ahead).
const String religiousDaysAsset = 'assets/holidays/tr_religious.json';

/// Years left in the list before a newer one is looked for online.
const int religiousDaysYearsAhead = 2;

@Riverpod(keepAlive: true)
ReligiousDaysSource religiousDaysSource(Ref ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return GithubReligiousDaysSource(client);
}

/// Bundled text of [religiousDaysAsset] (overridden in tests).
@Riverpod(keepAlive: true)
Future<String> bundledReligiousDays(Ref ref) =>
    rootBundle.loadString(religiousDaysAsset);

/// The newest religious days list: bundled, or downloaded earlier. When it
/// runs out within [religiousDaysYearsAhead] years, a newer one is
/// downloaded in the background and kept for next time.
@Riverpod(keepAlive: true)
Future<ReligiousDays> religiousDays(Ref ref) async {
  final settings = ref.read(settingsRepositoryProvider);
  var best = ReligiousDays.empty;
  void consider(String? json, String what) {
    if (json == null) return;
    try {
      final days = ReligiousDays.parse(json);
      if (days.version > best.version) best = days;
    } on FormatException catch (e) {
      debugPrint('Religious days ($what) unreadable: $e');
    }
  }

  consider(await ref.read(bundledReligiousDaysProvider.future), 'bundled');
  try {
    consider(await settings.loadReligiousDays(), 'saved');
  } on Object catch (e) {
    debugPrint('Saved religious days not read: $e');
  }

  if (best.lastYear < clock.now().year + religiousDaysYearsAhead) {
    final source = ref.read(religiousDaysSourceProvider);
    unawaited(() async {
      final json = await source.fetch();
      if (json == null) return;
      try {
        final fetched = ReligiousDays.parse(json);
        if (fetched.version <= best.version) return;
        await settings.saveReligiousDays(json);
        // Shown from now on.
        ref.invalidateSelf();
      } on Object catch (e) {
        debugPrint('Downloaded religious days not used: $e');
      }
    }());
  }
  return best;
}

/// Which holidays the calendar and Today show (device setting).
@Riverpod(keepAlive: true)
class HolidaySettings extends _$HolidaySettings {
  @override
  Future<HolidayFilter> build() async {
    final settings = ref.read(settingsRepositoryProvider);
    return HolidayFilter(
      official: !await settings.loadFlag(SettingsFlag.officialHolidaysHidden),
      religious: !await settings.loadFlag(SettingsFlag.religiousDaysHidden),
    );
  }

  Future<void> setOfficial({required bool shown}) async {
    final current = await future;
    state = AsyncData(
      HolidayFilter(official: shown, religious: current.religious),
    );
    await ref
        .read(settingsRepositoryProvider)
        .saveFlag(SettingsFlag.officialHolidaysHidden, value: !shown);
  }

  Future<void> setReligious({required bool shown}) async {
    final current = await future;
    state = AsyncData(
      HolidayFilter(official: current.official, religious: shown),
    );
    await ref
        .read(settingsRepositoryProvider)
        .saveFlag(SettingsFlag.religiousDaysHidden, value: !shown);
  }
}

/// Shown holidays on the 42 grid days of [month], by day.
@riverpod
Future<Map<DateTime, List<Holiday>>> monthHolidays(
  Ref ref,
  DateTime month,
) async {
  final filter = await ref.watch(holidaySettingsProvider.future);
  if (!filter.any) return const {};
  final religious = await ref.watch(religiousDaysProvider.future);
  final days = CalendarView.gridDays(month);
  return Holidays.byDay(
    Holidays.between(days.first, days.last, religious, filter),
  );
}

/// Shown holidays from [from] for a year, and the long breaks they make.
@riverpod
Future<({List<Holiday> holidays, List<LongBreak> breaks})> upcomingHolidays(
  Ref ref,
  DateTime from,
) async {
  final filter = await ref.watch(holidaySettingsProvider.future);
  final religious = await ref.watch(religiousDaysProvider.future);
  final to = DateTime.utc(from.year + 1, from.month, from.day);
  final all = Holidays.between(from, to, religious, const HolidayFilter());
  return (
    holidays: [
      for (final h in all)
        if (filter.allows(h.kind)) h,
    ],
    // Days off count whether or not they are shown.
    breaks: [
      for (final b in Holidays.longBreaks(all))
        if (!b.end.isBefore(from)) b,
    ],
  );
}
