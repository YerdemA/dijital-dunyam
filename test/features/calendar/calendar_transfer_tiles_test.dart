import 'dart:convert';

import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_transfer_tiles.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 1400);

  Future<void> openSettings(WidgetTester tester, TestDeps deps) async {
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(CalendarTransferTiles.importKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
  }

  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 50 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  testWidgets('export with no events says so', (tester) async {
    final deps = TestDeps();
    await openSettings(tester, deps);
    await tester.tap(find.byKey(CalendarTransferTiles.exportKey));
    await settle(
      tester,
      () => find.text(l10n.icsExportEmpty).evaluate().isNotEmpty,
    );
    expect(find.text(l10n.icsExportEmpty), findsOneWidget);
    expect(deps.exporter.exports, isEmpty);
  });

  testWidgets('export hands an .ics file to the exporter', (tester) async {
    final exporter = FakeFileExporter(savesToFile: true)
      ..result = FileExportResult.saved;
    final deps = TestDeps(exporter: exporter);
    await tester.runAsync(
      () => DriftEventRepository(deps.db).createEvent(
        title: 'Toplantı',
        allDay: false,
        start: DateTime.utc(2026, 12, 10, 7),
        end: DateTime.utc(2026, 12, 10, 8),
        timeZone: 'Europe/Istanbul',
      ),
    );
    await openSettings(tester, deps);
    await tester.tap(find.byKey(CalendarTransferTiles.exportKey));
    await settle(tester, () => exporter.exports.isNotEmpty);

    final export = exporter.exports.single;
    expect(export.type, ExportFileType.ics);
    expect(export.fileName, endsWith('.ics'));
    expect(utf8.decode(export.bytes), contains('SUMMARY:Toplantı'));
    expect(find.text(l10n.icsSaved(1)), findsOneWidget);
  });

  testWidgets('import adds events and reports duplicates', (tester) async {
    const ics =
        'BEGIN:VCALENDAR\r\n'
        'BEGIN:VEVENT\r\n'
        'DTSTART;VALUE=DATE:20270101\r\n'
        'SUMMARY:Yılbaşı\r\n'
        'END:VEVENT\r\n'
        'END:VCALENDAR\r\n';
    final deps = TestDeps()..importer.next = utf8.encode(ics);
    await openSettings(tester, deps);

    await tester.tap(find.byKey(CalendarTransferTiles.importKey));
    await settle(
      tester,
      () => find.text(l10n.icsImported(1)).evaluate().isNotEmpty,
    );
    expect(find.text(l10n.icsImported(1)), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.byKey(CalendarTransferTiles.importKey));
    final again = l10n.icsImportedSkipped(0, 1);
    await settle(tester, () => find.text(again).evaluate().isNotEmpty);
    expect(find.text(again), findsOneWidget);
  });

  testWidgets('a file that is not a calendar is refused', (tester) async {
    final deps = TestDeps()..importer.next = utf8.encode('{"a": 1}');
    await openSettings(tester, deps);
    await tester.tap(find.byKey(CalendarTransferTiles.importKey));
    await settle(
      tester,
      () => find.text(l10n.icsInvalid).evaluate().isNotEmpty,
    );
    expect(find.text(l10n.icsInvalid), findsOneWidget);
  });
}
