import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/calendar/data/plugin_device_calendar_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_widgets.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  final now = DateTime.utc(2026, 12, 2, 10);

  DeviceEvent event(
    String id,
    DateTime start,
    DateTime end, {
    bool allDay = false,
    String? title,
    String? calendar,
  }) => DeviceEvent(
    id: id,
    title: title ?? 'Telefon $id',
    start: start,
    end: end,
    isAllDay: allDay,
    color: 0xFF3366CC,
    calendarId: calendar,
  );

  group('duplicates', () {
    test('the same event from several calendars is kept once', () {
      final day = DateTime.utc(2027);
      final next = DateTime.utc(2027, 1, 2);
      final events = DeviceEvents.distinct([
        event('a', day, next, allDay: true, title: 'Yılbaşı', calendar: '4'),
        event('b', day, next, allDay: true, title: 'Yılbaşı ', calendar: '9'),
        event('c', day, next, allDay: true, title: 'yılbaşı', calendar: '10'),
        // Same title, other day or not all-day: different events.
        event(
          'd',
          next,
          DateTime.utc(2027, 1, 3),
          allDay: true,
          title: 'Yılbaşı',
        ),
        event('e', day, next, title: 'Yılbaşı'),
      ]);
      expect([for (final e in events) e.id], ['a', 'd', 'e']);
    });
  });

  group('grouping by day', () {
    final days = CalendarView.gridDays(DateTime.utc(2026, 12));

    test('timed, multi-day and all-day events land on their days', () {
      final byDay = DeviceEvents.byDay(
        [
          event(
            'a',
            DateTime.utc(2026, 12, 2, 9),
            DateTime.utc(2026, 12, 2, 10),
          ),
          event(
            'b',
            DateTime.utc(2026, 12, 3, 22),
            DateTime.utc(2026, 12, 4, 2),
          ),
          event(
            'c',
            DateTime.utc(2026, 12, 5),
            DateTime.utc(2026, 12, 7),
            allDay: true,
          ),
        ],
        days,
        tz.UTC,
      );
      List<String> on(int day) => [
        for (final e in byDay[DateTime.utc(2026, 12, day)] ?? <DeviceEvent>[])
          e.id,
      ];
      expect(on(2), ['a']);
      expect(on(3), ['b']);
      expect(on(4), ['b']);
      expect(on(5), ['c']);
      expect(on(6), ['c']);
      expect(on(7), isEmpty, reason: 'all-day end is exclusive');
    });

    test('calendar colors', () {
      expect(PluginDeviceCalendarSource.parseHex('#3366CC'), 0xFF3366CC);
      expect(PluginDeviceCalendarSource.parseHex('80112233'), 0x80112233);
      expect(PluginDeviceCalendarSource.parseHex('xyz'), isNull);
      expect(PluginDeviceCalendarSource.parseHex(null), isNull);
    });
  });

  group('calendar page', () {
    Future<TestDeps> open(
      WidgetTester tester,
      FakeDeviceCalendarSource source,
    ) async {
      final deps = TestDeps(phoneCalendar: source);
      await tester.pumpAppAt(phone, deps: deps);
      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      return deps;
    }

    void calendarTest(String name, Future<void> Function(WidgetTester) body) {
      testWidgets(
        name,
        (tester) => withClock(Clock.fixed(now), () => body(tester)),
      );
    }

    calendarTest('asks once; showing lists the phone events', (tester) async {
      final source = FakeDeviceCalendarSource()
        ..events.add(
          event(
            '1',
            DateTime.utc(2026, 12, 2, 14),
            DateTime.utc(2026, 12, 2, 15),
          ),
        );
      final deps = await open(tester, source);
      expect(find.byKey(DeviceCalendarKeys.prompt), findsOneWidget);
      expect(find.text('Telefon 1'), findsNothing);

      await tester.tap(find.byKey(DeviceCalendarKeys.show));
      await tester.pumpAndSettle();

      expect(find.byKey(DeviceCalendarKeys.prompt), findsNothing);
      expect(find.text('Telefon 1'), findsOneWidget);
      expect(
        find.text(l10n.deviceCalendarEventLabel('14:00 – 15:00')),
        findsOneWidget,
      );
      expect(deps.settings.flags[SettingsFlag.deviceCalendarShown], isTrue);

      await tester.tap(find.text('Telefon 1'));
      await tester.pump();
      expect(source.opened, ['1']);
    });

    calendarTest('"not now" hides the card and shows nothing', (tester) async {
      final source = FakeDeviceCalendarSource()
        ..events.add(
          event(
            '1',
            DateTime.utc(2026, 12, 2, 14),
            DateTime.utc(2026, 12, 2, 15),
          ),
        );
      await open(tester, source);
      await tester.tap(find.byKey(DeviceCalendarKeys.dismiss));
      await tester.pumpAndSettle();

      expect(find.byKey(DeviceCalendarKeys.prompt), findsNothing);
      expect(find.text('Telefon 1'), findsNothing);
      expect(source.current, DeviceCalendarAccess.notAsked);
    });

    calendarTest('a refused permission points to the settings', (tester) async {
      final source = FakeDeviceCalendarSource()
        ..nextAccess = DeviceCalendarAccess.denied;
      await open(tester, source);
      await tester.tap(find.byKey(DeviceCalendarKeys.show));
      await tester.pumpAndSettle();

      expect(find.text(l10n.deviceCalendarDenied), findsOneWidget);
      await tester.tap(find.text(l10n.deviceCalendarOpenSettings));
      await tester.pump();
      expect(source.settingsOpened, 1);
    });

    calendarTest('copies show once; a calendar can be turned off', (
      tester,
    ) async {
      final today = DateTime.utc(2026, 12, 2);
      final tomorrow = DateTime.utc(2026, 12, 3);
      final source = FakeDeviceCalendarSource()
        ..current = DeviceCalendarAccess.granted
        ..calendarList.addAll(const [
          PhoneCalendar(id: '4', name: 'Tatiller', account: 'a@x.co'),
          PhoneCalendar(id: '9', name: 'Tatiller', account: 'b@x.co'),
          PhoneCalendar(
            id: '1',
            name: 'calendar_displayname_local',
            account: 'account_name_local',
            isLocal: true,
          ),
        ])
        ..events.addAll([
          for (final c in ['4', '9'])
            event(
              'h$c',
              today,
              tomorrow,
              allDay: true,
              title: 'Tatil',
              calendar: c,
            ),
          event(
            'p',
            DateTime.utc(2026, 12, 2, 14),
            DateTime.utc(2026, 12, 2, 15),
            calendar: '1',
          ),
        ]);
      final deps = TestDeps(phoneCalendar: source);
      deps.settings.flags
        ..[SettingsFlag.deviceCalendarAsked] = true
        ..[SettingsFlag.deviceCalendarShown] = true;
      await tester.pumpAppAt(phone, deps: deps);
      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      expect(find.text('Tatil'), findsOneWidget);
      expect(find.text('Telefon p'), findsOneWidget);

      await tester.tap(find.text(l10n.navToday).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.settingsTitle));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(DeviceCalendarKeys.choose),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      // Built is not yet on screen: bring it fully into view.
      await tester.ensureVisible(find.byKey(DeviceCalendarKeys.choose));
      await tester.pumpAndSettle();
      expect(find.text(l10n.deviceCalendarChooseSubtitle(3, 3)), findsOne);
      await tester.tap(find.byKey(DeviceCalendarKeys.choose));
      await tester.pumpAndSettle();
      expect(find.text(l10n.deviceCalendarLocalName), findsOneWidget);
      expect(find.text(l10n.deviceCalendarOnThisPhone), findsOneWidget);
      expect(find.text('a@x.co'), findsOneWidget);

      await tester.tap(find.byKey(DeviceCalendarKeys.calendar('1')));
      await tester.pumpAndSettle();
      expect(deps.settings.hiddenPhoneCalendars, {'1'});
      await tester.tapAt(const Offset(200, 20));
      await tester.pumpAndSettle();
      expect(find.text(l10n.deviceCalendarChooseSubtitle(2, 3)), findsOne);

      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      expect(find.text('Tatil'), findsOneWidget);
      expect(find.text('Telefon p'), findsNothing);
    });

    calendarTest('without a phone calendar nothing is offered', (tester) async {
      await tester.pumpAppAt(phone, deps: TestDeps());
      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      expect(find.byKey(DeviceCalendarKeys.prompt), findsNothing);
    });
  });
}
