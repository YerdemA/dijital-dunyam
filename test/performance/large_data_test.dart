import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_card.dart';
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
