import 'dart:convert';
import 'dart:io';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

void main() {
  final bundled = ReligiousDays.parse(
    File(religiousDaysAsset).readAsStringSync(),
  );

  List<Holiday> on(DateTime day, {HolidayFilter? filter}) =>
      Holidays.between(day, day, bundled, filter ?? const HolidayFilter());

  group('bundled list (Diyanet)', () {
    test('covers 2026–2031 with both feasts every year', () {
      expect(bundled.firstYear, 2026);
      expect(bundled.lastYear, 2031);
      for (var y = 2026; y <= 2031; y++) {
        final feasts = bundled.days.where((h) => h.date.year == y);
        expect(
          feasts.where((h) => h.kind == HolidayKind.ramadanFeast),
          hasLength(3),
          reason: '$y',
        );
        expect(
          feasts.where((h) => h.kind == HolidayKind.sacrificeFeast),
          hasLength(4),
          reason: '$y',
        );
      }
    });

    test('feasts: eve half day, then numbered full days', () {
      expect(on(d(2026, 3, 19)).single.dayOff, DayOff.half);
      final second = on(d(2026, 3, 21)).single;
      expect(second.kind, HolidayKind.ramadanFeast);
      expect((second.day, second.length), (2, 3));
      expect(second.dayOff, DayOff.full);
      expect(on(d(2026, 5, 30)).single.day, 4);
      expect(on(d(2026, 5, 31)), isEmpty);
    });

    test('kandils are nights and not days off', () {
      final berat = on(d(2027, 1, 22)).single;
      expect(berat.kind, HolidayKind.berat);
      expect(berat.kind.isNight, isTrue);
      expect(berat.dayOff, DayOff.none);
      // Regaip is always a Thursday evening.
      for (final h in bundled.days.where((h) => h.kind == HolidayKind.regaip)) {
        expect(h.date.weekday, DateTime.thursday, reason: '${h.date}');
      }
    });
  });

  group('public holidays', () {
    test('fixed dates, 28 October half day', () {
      expect(Holidays.official(2026).map((h) => h.date.month), [
        1,
        4,
        5,
        5,
        7,
        8,
        10,
        10,
      ]);
      expect(on(d(2026, 10, 28)).single.dayOff, DayOff.half);
      expect(on(d(2026, 10, 29)).single.kind, HolidayKind.republic);
    });

    test('switches: feasts show with either one', () {
      const officialOnly = HolidayFilter(religious: false);
      const religiousOnly = HolidayFilter(official: false);
      expect(on(d(2026, 3, 20), filter: officialOnly), hasLength(1));
      expect(on(d(2026, 3, 20), filter: religiousOnly), hasLength(1));
      expect(on(d(2027, 1, 22), filter: officialOnly), isEmpty);
      expect(on(d(2026, 10, 29), filter: religiousOnly), isEmpty);
      expect(
        on(
          d(2026, 3, 20),
          filter: const HolidayFilter(official: false, religious: false),
        ),
        isEmpty,
      );
    });

    test('a range spans years, sorted by date', () {
      final days = Holidays.between(
        d(2026, 12, 30),
        d(2027, 1, 5),
        bundled,
        const HolidayFilter(),
      );
      expect(days.map((h) => h.kind), [HolidayKind.newYear, HolidayKind.mirac]);
    });
  });

  group('reading a list', () {
    String json(List<Object?> days, {int version = 2}) => jsonEncode({
      'version': version,
      'firstYear': 2032,
      'lastYear': 2032,
      'days': days,
    });

    test('feasts are expanded; unknown kinds are skipped', () {
      final days = ReligiousDays.parse(
        json([
          {'date': '2032-01-13', 'kind': 'ramadanFeast', 'length': 3},
          {'date': '2032-02-01', 'kind': 'yeniBirGun'},
        ]),
      );
      expect(days.version, 2);
      expect(days.days.map((h) => h.date), [
        d(2032, 1, 13),
        d(2032, 1, 14),
        d(2032, 1, 15),
      ]);
    });

    test('broken lists are rejected', () {
      for (final bad in [
        'not json',
        '[]',
        '{"version": 1}',
        json([
          {'date': 'yarın', 'kind': 'berat'},
        ]),
        json([
          {'date': '2032-01-13', 'kind': 'ramadanFeast', 'length': 40},
        ]),
      ]) {
        expect(
          () => ReligiousDays.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
    });
  });

  group('long breaks', () {
    final y2026 = Holidays.between(
      d(2026, 1, 1),
      d(2026, 12, 31),
      bundled,
      const HolidayFilter(),
    );
    final breaks = Holidays.longBreaks(y2026);
    LongBreak around(DateTime day) => breaks.singleWhere(
      (b) => !day.isBefore(b.start) && !day.isAfter(b.end),
    );

    test('Kurban Bayramı and the weekend: 5 days, 9 with two days off', () {
      final b = around(d(2026, 5, 28));
      expect((b.start, b.end, b.length), (d(2026, 5, 27), d(2026, 5, 31), 5));
      // Monday and the eve (a half day) join it to the weekend before.
      expect(b.bridgeDays, [d(2026, 5, 25), d(2026, 5, 26)]);
      expect(b.joinedLength, 9);
    });

    test('a Thursday holiday: one bridge day makes 4', () {
      final b = around(d(2026, 10, 29));
      expect(b.length, 1);
      expect(b.bridgeDays, [d(2026, 10, 30)]);
      expect(b.joinedLength, 4);
    });

    test('a Friday holiday is a long weekend by itself', () {
      // 1 May 2026 is a Friday.
      final b = around(d(2026, 5, 1));
      expect((b.start, b.end), (d(2026, 5, 1), d(2026, 5, 3)));
    });
  });

  group('newer lists', () {
    late InMemorySettingsRepository settings;
    late FakeReligiousDaysSource source;

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          religiousDaysSourceProvider.overrideWithValue(source),
          bundledReligiousDaysProvider.overrideWith(
            (ref) async => File(religiousDaysAsset).readAsStringSync(),
          ),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    final newer = jsonEncode({
      'version': 99,
      'firstYear': 2026,
      'lastYear': 2040,
      'days': [
        {'date': '2035-01-01', 'kind': 'berat'},
      ],
    });

    setUp(() {
      settings = InMemorySettingsRepository();
      source = FakeReligiousDaysSource();
    });

    test('nothing is downloaded while the list lasts', () async {
      final days = await withClock(
        Clock.fixed(DateTime(2026, 12, 4)),
        () => container().read(religiousDaysProvider.future),
      );
      expect(days.lastYear, 2031);
      expect(source.fetches, 0);
    });

    test('near its end a newer list is downloaded, kept and used', () async {
      source.next = newer;
      final c = container();
      await withClock(Clock.fixed(DateTime(2030, 3)), () async {
        expect((await c.read(religiousDaysProvider.future)).lastYear, 2031);
        await pumpEventQueue();
        expect(source.fetches, 1);
        expect(settings.religiousDays, newer);
        expect((await c.read(religiousDaysProvider.future)).version, 99);
      });
    });

    test('a broken download is ignored', () async {
      source.next = '{"bozuk": true}';
      final c = container();
      await withClock(Clock.fixed(DateTime(2030, 3)), () async {
        await c.read(religiousDaysProvider.future);
        await pumpEventQueue();
      });
      expect(settings.religiousDays, isNull);
    });
  });
}
