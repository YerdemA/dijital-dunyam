import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/features/backup/data/drift_backup_repository.dart';
import 'package:dijital_dunyam/features/backup/presentation/backup_section.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 1400);

  Future<TestDeps> openSettings(WidgetTester tester, {TestDeps? deps}) async {
    final d = await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    // Both buttons: scroll to each (the list is longer than the window).
    for (final key in [BackupSection.importKey, BackupSection.exportKey]) {
      await tester.scrollUntilVisible(
        find.byKey(key),
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }
    await tester.pumpAndSettle();
    return d;
  }

  /// Lets real database work (in-memory SQLite) finish.
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 50 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> addNote(AppDatabase db, String title) =>
      db.into(db.notes).insert(NotesCompanion.insert(title: Value(title)));

  testWidgets('export hands a JSON backup to the exporter', (tester) async {
    final exporter = FakeFileExporter(savesToFile: true)
      ..result = FileExportResult.saved;
    final deps = TestDeps(exporter: exporter);
    await tester.runAsync(() => addNote(deps.db, 'Alışveriş'));
    await openSettings(tester, deps: deps);

    await tester.tap(find.byKey(BackupSection.exportKey));
    await settle(tester, () => exporter.exports.isNotEmpty);

    final export = exporter.exports.single;
    expect(export.type, ExportFileType.json);
    expect(export.fileName, startsWith('sebbo-yedek-'));
    expect(export.fileName, endsWith('.json'));
    final json = jsonDecode(utf8.decode(export.bytes)) as Map<String, Object?>;
    expect(json['format'], DriftBackupRepository.format);
    expect(find.text(l10n.backupSaved), findsOneWidget);
  });

  testWidgets('restore asks first, then merges and reports', (tester) async {
    // A backup made on another device with one note.
    final other = inMemoryDatabase();
    final bytes = await tester.runAsync(() async {
      await addNote(other, 'Başka cihaz');
      final data = await DriftBackupRepository(
        other,
        FakeCoverStore(),
      ).export();
      await other.close();
      return data;
    });
    final deps = TestDeps()..importer.next = bytes;
    await openSettings(tester, deps: deps);

    await tester.tap(find.byKey(BackupSection.importKey));
    await settle(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
    expect(find.text(l10n.backupRestoreTitle), findsOneWidget);

    await tester.tap(find.text(l10n.backupRestoreAction));
    await settle(
      tester,
      () => find.text(l10n.backupRestored(1, 0)).evaluate().isNotEmpty,
    );
    expect(find.text(l10n.backupRestored(1, 0)), findsOneWidget);
    final notes = await tester.runAsync(
      () => deps.db.select(deps.db.notes).get(),
    );
    expect(notes!.single.title, 'Başka cihaz');
  });

  testWidgets('cancelling the dialog changes nothing', (tester) async {
    final other = inMemoryDatabase();
    final bytes = await tester.runAsync(() async {
      await addNote(other, 'Başka cihaz');
      final data = await DriftBackupRepository(
        other,
        FakeCoverStore(),
      ).export();
      await other.close();
      return data;
    });
    final deps = TestDeps()..importer.next = bytes;
    await openSettings(tester, deps: deps);

    await tester.tap(find.byKey(BackupSection.importKey));
    await settle(tester, () => find.byType(AlertDialog).evaluate().isNotEmpty);
    await tester.tap(find.text(l10n.cancel));
    await tester.pumpAndSettle();

    final notes = await tester.runAsync(
      () => deps.db.select(deps.db.notes).get(),
    );
    expect(notes, isEmpty);
  });

  testWidgets('a file that is not a backup is reported', (tester) async {
    final deps = TestDeps()..importer.next = utf8.encode('{"a": 1}');
    await openSettings(tester, deps: deps);

    await tester.tap(find.byKey(BackupSection.importKey));
    await settle(
      tester,
      () => find.text(l10n.backupInvalid).evaluate().isNotEmpty,
    );

    expect(find.text(l10n.backupInvalid), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });
}
