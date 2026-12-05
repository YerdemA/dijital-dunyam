import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:dijital_dunyam/features/home_widgets/presentation/home_widget_links.dart';
import 'package:dijital_dunyam/features/home_widgets/presentation/home_widget_sync.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_page.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  final today = DateTime.utc(2026, 12, 2);
  final made = DateTime.utc(2026, 11);

  Routine routine(String id, String name, {List<int> times = const []}) =>
      Routine(
        id: id,
        name: name,
        frequency: RoutineFrequency.daily,
        startDate: made,
        createdAt: made,
        updatedAt: made,
        times: times,
      );

  RoutineCheck check(String id, int slot) =>
      RoutineCheck(routineId: id, day: today, slot: slot, completedAt: made);

  group('routine rows', () {
    test('due ones by first time; taps mark the next open slot', () {
      final rows = HomeWidgetSnapshot.routinesFor(
        [
          routine('w', 'Su', times: [540, 720, 1080]),
          routine('r', 'Kitap'),
          routine('m', 'Meditasyon', times: [420]),
          routine(
            'later',
            'Yarın',
          ).copyWith(startDate: today.add(const Duration(days: 1))),
        ],
        [check('w', 540), check('m', 420)],
        today,
      );
      expect(rows.map((r) => r.name), ['Meditasyon', 'Su', 'Kitap']);
      final water = rows[1];
      expect((water.doneSlots, water.totalSlots), (1, 3));
      expect(water.tapSlot, 720);
      expect(water.done, isFalse);
      final meditation = rows.first;
      expect(meditation.done, isTrue);
      expect(meditation.tapSlot, 420, reason: 'a tap unmarks it');
    });

    test('at most four rows', () {
      final rows = HomeWidgetSnapshot.routinesFor(
        [for (var i = 0; i < 6; i++) routine('$i', 'R$i')],
        const [],
        today,
      );
      expect(rows, hasLength(HomeWidgetSnapshot.maxLines));
    });
  });

  test('data keys and toggle links round trip', () {
    final snapshot = HomeWidgetSnapshot(
      date: today,
      todayTitle: '2 Aralık Çarşamba',
      todayWeekday: 'Çarşamba',
      todayMonth: 'Aralık',
      todayLines: const [(kind: WidgetLineKind.event, text: '14:00 · Dişçi')],
      todayEmpty: 'boş',
      routinesTitle: 'Rutinler',
      routinesEmpty: 'yok',
      routines: HomeWidgetSnapshot.routinesFor(
        [
          routine('w', 'Su', times: [540, 720]),
        ],
        [check('w', 540)],
        today,
      ),
      staleHint: 'aç',
      newNoteLabel: 'Yeni not',
    );
    final data = snapshot.toData();
    expect(data['date'], '2026-12-02');
    expect(data['today.count'], 1);
    expect(data['today.line0'], '14:00 · Dişçi');
    expect(data['today.line0.kind'], 'event');
    expect(data['today.line3'], '');
    expect(data['today.day'], '2');
    expect(data['today.weekday'], 'Çarşamba');
    expect(data['routines.done'], 0);
    expect(data['routines.count'], 1);
    expect(data['routine0.progress'], '1/2');
    expect(data['routine0.done'], false);
    final toggle = HomeWidgetLinks.toggleOf(
      Uri.parse(data['routine0.uri']! as String),
    );
    expect(toggle, (id: 'w', slot: 720, done: true, day: today));
    expect(HomeWidgetLinks.toggleOf(Uri.parse('sebbo://open/today')), isNull);
    expect(
      HomeWidgetLinks.toggleOf(Uri.parse('sebbo://routine-toggle?id=w')),
      isNull,
    );
    expect(
      data.values.every((v) => v is String || v is int || v is bool),
      isTrue,
    );
  });

  test('links open pages', () {
    expect(
      HomeWidgetLinkListener.routeOf(Uri.parse('sebbo://open/new-note')),
      AppRoutes.newNote,
    );
    expect(
      HomeWidgetLinkListener.routeOf(Uri.parse('sebbo://open/routines')),
      AppRoutes.routines,
    );
    expect(HomeWidgetLinkListener.routeOf(Uri.parse('sebbo://open/x')), isNull);
    expect(HomeWidgetLinkListener.routeOf(Uri.parse('https://a/b')), isNull);
    expect(HomeWidgetLinkListener.routeOf(null), isNull);
  });

  test('today lines: events, birthdays today, due tasks; overflow', () async {
    await initializeDateFormatting('tr');
    final event = Event(
      id: 'e',
      title: 'Dişçi',
      allDay: false,
      start: DateTime.utc(2026, 12, 2, 14),
      end: DateTime.utc(2026, 12, 2, 15),
      timeZone: 'UTC',
      createdAt: made,
      updatedAt: made,
    );
    Person person(String name, int day) => Person(
      id: name,
      name: name,
      month: 12,
      day: day,
      createdAt: made,
      updatedAt: made,
    );
    Task task(String title, DateTime? due) => Task(
      id: title,
      title: title,
      dueDate: due,
      createdAt: made,
      updatedAt: made,
    );
    final lines = todayWidgetLines(
      l10n,
      today: today,
      zone: tz.UTC,
      events: [
        EventOccurrence(event: event, start: event.start, end: event.end),
      ],
      people: [person('Ayşe', 2), person('Deniz', 9)],
      tasks: [task('Fatura', today), task('Sonra', DateTime.utc(2026, 12, 9))],
    );
    expect(lines, [
      (kind: WidgetLineKind.event, text: '14:00 – 15:00 · Dişçi'),
      (kind: WidgetLineKind.birthday, text: l10n.homeWidgetBirthday('Ayşe')),
      (kind: WidgetLineKind.task, text: 'Fatura'),
    ]);
    final many = todayWidgetLines(
      l10n,
      today: today,
      zone: tz.UTC,
      events: const [],
      people: const [],
      tasks: [for (var i = 0; i < 6; i++) task('T$i', today)],
    );
    expect(
      [for (final l in many) l.text],
      ['T0', 'T1', 'T2', l10n.homeWidgetMore(3)],
    );
    expect(many.last.kind, WidgetLineKind.more);
  });

  final now = DateTime.utc(2026, 12, 2, 10);

  testWidgets('the app publishes today to the widgets', (tester) async {
    await withClock(Clock.fixed(now), () async {
      final deps = TestDeps();
      await tester.runAsync(() async {
        await DriftRoutineRepository(deps.db)
            .createRoutine(name: 'Su iç', startDate: today, remind: false);
        await DriftEventRepository(deps.db).createEvent(
          title: 'Dişçi',
          allDay: false,
          start: DateTime.utc(2026, 12, 2, 14),
          end: DateTime.utc(2026, 12, 2, 15),
        );
        await DriftPersonRepository(deps.db)
            .createPerson(name: 'Ayşe', month: 12, day: 2);
      });
      await tester.pumpAppAt(const Size(400, 860), deps: deps);
      for (var i = 0; i < 20 && deps.homeWidgets.published.isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(HomeWidgetSync.debounce);
      }
      final snapshot = deps.homeWidgets.published.last;
      expect(snapshot.date, today);
      expect(
        [for (final l in snapshot.todayLines) l.text],
        ['14:00 – 15:00 · Dişçi', l10n.homeWidgetBirthday('Ayşe')],
      );
      expect(snapshot.todayWeekday, 'Çarşamba');
      expect(snapshot.routines.single.name, 'Su iç');
      expect(snapshot.routinesTitle, l10n.homeWidgetRoutinesTitle);
    });
  });

  testWidgets('the + on the widget opens a new note', (tester) async {
    final deps = TestDeps();
    deps.homeWidgets.initial = Uri.parse('sebbo://open/new-note');
    await tester.pumpAppAt(const Size(400, 860), deps: deps);
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsOneWidget);
    // Back lands on the notes list.
    deps.homeWidgets.linkController.add(Uri.parse('sebbo://open/today'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsNothing);
  });
}
