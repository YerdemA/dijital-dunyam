import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const compact = Size(400, 800);
  const medium = Size(900, 800);
  const expanded = Size(1300, 800);

  NavigationRail rail(WidgetTester tester) =>
      tester.widget<NavigationRail>(find.byType(NavigationRail));

  group('AdaptiveScaffold layout', () {
    testWidgets('compact (<600): bottom NavigationBar, no rail', (
      tester,
    ) async {
      await tester.pumpAppAt(compact);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byKey(AdaptiveScaffold.fabKey), findsOneWidget);
    });

    testWidgets('medium (600–1199): collapsed NavigationRail', (tester) async {
      await tester.pumpAppAt(medium);
      expect(find.byType(NavigationBar), findsNothing);
      expect(rail(tester).extended, isFalse);
    });

    testWidgets('expanded (>=1200): extended NavigationRail', (tester) async {
      await tester.pumpAppAt(expanded);
      expect(rail(tester).extended, isTrue);
      expect(find.text(l10n.quickAddLabel), findsOneWidget);
    });

    testWidgets('switches bar <-> rail when the window is resized', (
      tester,
    ) async {
      await tester.pumpAppAt(expanded);
      expect(find.byType(NavigationRail), findsOneWidget);

      await tester.resizeTo(compact);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      await tester.resizeTo(medium);
      expect(find.byType(NavigationRail), findsOneWidget);
    });
  });

  group('AdaptiveScaffold navigation', () {
    testWidgets('opens on Today and switches tabs', (tester) async {
      await tester.pumpAppAt(compact);
      expect(find.text(l10n.emptyTodayMessage), findsOneWidget);

      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      expect(find.byKey(CalendarPage.todayKey), findsOneWidget);

      await tester.tap(find.text(l10n.navLibrary));
      await tester.pumpAndSettle();
      expect(find.text(l10n.libraryNotesTitle), findsOneWidget);
    });

    testWidgets('keeps the selected tab across a layout change', (
      tester,
    ) async {
      await tester.pumpAppAt(compact);
      await tester.tap(find.text(l10n.navRoutines));
      await tester.pumpAndSettle();

      await tester.resizeTo(expanded);
      expect(rail(tester).selectedIndex, 2);
      expect(find.text(l10n.emptyRoutinesMessage), findsOneWidget);
    });

    testWidgets('profile button opens settings', (tester) async {
      await tester.pumpAppAt(compact);
      await tester.tap(find.byTooltip(l10n.settingsTitle));
      await tester.pumpAndSettle();
      expect(find.text(l10n.notificationsSectionTitle), findsOneWidget);
    });
  });

  group('Quick add', () {
    testWidgets('"+" opens the sheet', (tester) async {
      await tester.pumpAppAt(compact);
      await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsOneWidget);
    });

    testWidgets('Ctrl+N opens the sheet and Esc closes it', (tester) async {
      await tester.pumpAppAt(expanded);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(QuickAddSheet), findsNothing);
    });
  });
}
