import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_card.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/search/presentation/search_page.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

/// Performance (Faz 12.6): a heavy user's data (5 000 notes, 2 000 events,
/// a fifth of them repeating) must not make the app slow to open. Budgets
/// are loose (CI machines are slow); the times are printed for comparison.
void main() {
  final l10n = AppLocalizationsTr();
  final now = DateTime.utc(2026, 12, 2, 10);
  const phone = Size(400, 860);
  const notes = 5000;
  const events = 2000;

  Future<void> fill(AppDatabase db) => db.batch((b) {
    b
      ..insertAll(db.notes, [
        for (var i = 0; i < notes; i++)
          NotesCompanion.insert(
            title: Value('Not $i'),
            body: Value('Satır $i\n' * 5),
            searchText: Value(SearchText.of(['Not $i', 'Satır $i'])),
          ),
      ])
      ..insertAll(db.events, [
        for (var i = 0; i < events; i++)
          EventsCompanion.insert(
            title: 'Etkinlik $i',
            startAt: DateTime.utc(2026, 1 + i % 12, 1 + i % 28, 9),
            endAt: DateTime.utc(2026, 1 + i % 12, 1 + i % 28, 10),
            timeZone: 'UTC',
            rrule: Value(i % 5 == 0 ? 'FREQ=WEEKLY' : null),
          ),
      ]);
  });

  const routines = 50;
  const days = 365;

  Future<void> fillRoutines(AppDatabase db) => db.batch((b) {
    final start = DateTime.utc(2025, 12, 2);
    b
      ..insertAll(db.routines, [
        for (var r = 0; r < routines; r++)
          RoutinesCompanion.insert(
            id: Value('r$r'),
            name: 'Rutin $r',
            frequency: r.isEven
                ? RoutineFrequency.daily
                : RoutineFrequency.timesPerWeek,
            intervalDays: Value(r.isEven ? 1 : 3),
            startDate: start,
            icon: RoutineIcon.check,
          ),
      ])
      ..insertAll(db.routineLogs, [
        for (var r = 0; r < routines; r++)
          for (var d = 0; d < days; d++)
            if ((d + r) % 3 != 0)
              RoutineLogsCompanion.insert(
                routineId: 'r$r',
                day: DateTime.utc(2025, 12, 2 + d),
                slot: RoutineSchedule.untimed,
                completedAt: Value(start),
              ),
      ]);
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('routines with a year of history; searching notes', (
    tester,
  ) async {
    await withClock(Clock.fixed(now), () async {
      final deps = TestDeps();
      await tester.runAsync(() async {
        await fill(deps.db);
        await fillRoutines(deps.db);
      });
      await tester.pumpAppAt(phone, deps: deps);

      final routinesTab = Stopwatch()..start();
      await tester.tap(find.text(l10n.navRoutines).last);
      await settle(tester);
      routinesTab.stop();
      expect(find.text('Rutin 0'), findsWidgets);

      await tester.tap(find.text(l10n.navToday).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(l10n.searchTooltip).first);
      await tester.pumpAndSettle();
      final search = Stopwatch()..start();
      await tester.enterText(find.byKey(SearchPage.fieldKey), 'satır 4999');
      await tester.pump(SearchPage.debounce);
      await settle(tester);
      search.stop();

      debugPrint(
        'Large data: routines ${routinesTab.elapsedMilliseconds} ms, '
        'search ${search.elapsedMilliseconds} ms',
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Not 4999'), findsWidgets);
      const budget = Duration(seconds: 10);
      expect(routinesTab.elapsed, lessThan(budget));
      expect(search.elapsed, lessThan(budget));
    });
  });

  testWidgets('opening with thousands of records', (tester) async {
    await withClock(Clock.fixed(now), () async {
      final deps = TestDeps();
      await tester.runAsync(() => fill(deps.db));

      final open = Stopwatch()..start();
      await tester.pumpAppAt(phone, deps: deps);
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      open.stop();

      final calendar = Stopwatch()..start();
      await tester.tap(find.text(l10n.navCalendar).last);
      await tester.pumpAndSettle();
      calendar.stop();

      final library = Stopwatch()..start();
      await tester.tap(find.text(l10n.navLibrary).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.libraryNotesTitle).first);
      for (
        var i = 0;
        i < 20 && find.byType(NotesPage).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      library.stop();

      debugPrint(
        'Large data: open ${open.elapsedMilliseconds} ms, calendar '
        '${calendar.elapsedMilliseconds} ms, notes '
        '${library.elapsedMilliseconds} ms',
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(NoteCard), findsWidgets);
      const budget = Duration(seconds: 10);
      expect(open.elapsed, lessThan(budget));
      expect(calendar.elapsed, lessThan(budget));
      expect(library.elapsed, lessThan(budget));
    });
  });
}
