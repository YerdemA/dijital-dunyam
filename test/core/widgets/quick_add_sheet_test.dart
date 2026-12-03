import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();

  testWidgets('shows the six item types; "Tablo" asks for a template', (
    tester,
  ) async {
    await tester.pumpAppAt(const Size(400, 800));
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();

    for (final label in [
      l10n.quickAddNote,
      l10n.quickAddEvent,
      l10n.quickAddRoutine,
      l10n.quickAddListItem,
      l10n.quickAddBirthday,
      l10n.quickAddTable,
    ]) {
      expect(find.text(label), findsOneWidget);
    }

    await tester.tap(find.text(l10n.quickAddTable));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsNothing);
    expect(find.text(l10n.tableTemplatePrompt), findsOneWidget);
    expect(find.text(l10n.comingSoon), findsNothing);
  });

  testWidgets('"Etkinlik" opens a new event on today', (tester) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 12, 2, 10)), () async {
      await tester.pumpAppAt(const Size(400, 800));
      await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.quickAddEvent));
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsNothing);
      expect(find.byType(EventFormPage), findsOneWidget);
      expect(find.text(l10n.newEvent), findsOneWidget);
      expect(find.textContaining('2 Ara'), findsWidgets);
    });
  });

  testWidgets('"Doğum günü" opens a new person', (tester) async {
    await tester.pumpAppAt(const Size(400, 800));
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.quickAddBirthday));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsNothing);
    expect(find.byType(PersonFormPage), findsOneWidget);
    expect(find.text(l10n.newPerson), findsOneWidget);
  });

  testWidgets('"Not" opens a new note editor', (tester) async {
    await tester.pumpAppAt(const Size(400, 800));
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.quickAddNote));
    await tester.pumpAndSettle();
    expect(find.byType(QuickAddSheet), findsNothing);
    expect(find.byType(NoteEditorPage), findsOneWidget);
  });

  testWidgets('option tiles are at least 48 dp tall', (tester) async {
    await tester.pumpAppAt(const Size(400, 800));
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    final tile = find.ancestor(
      of: find.text(l10n.quickAddNote),
      matching: find.byType(InkWell),
    );
    expect(tester.getSize(tile).height, greaterThanOrEqualTo(48));
  });
}
