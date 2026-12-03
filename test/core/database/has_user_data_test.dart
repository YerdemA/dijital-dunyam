import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/settings/data/drift_settings_repository.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/tables/data/drift_grid_repository.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });

  tearDown(() => db.close());

  test('fresh database (settings only) has no user data', () async {
    await DriftSettingsRepository(db)
        .saveAppearance(AppearanceSettings.defaults);
    expect(await db.hasUserData(), isFalse);
  });

  test('one live record in any module counts', () async {
    final note = await DriftNoteRepository(db).createNote(title: 'Not');
    expect(await db.hasUserData(), isTrue);
    await DriftNoteRepository(db).deleteNote(note.id);
    expect(await db.hasUserData(), isFalse, reason: 'deleted');

    await DriftGridRepository(db).createGrid(
      name: 'Tablo',
      kind: GridKind.blank,
      rows: ['A'],
      columns: ['B'],
    );
    expect(await db.hasUserData(), isTrue);
  });

  test('a standalone (test) reminder does not count', () async {
    await DriftReminderRepository(db).create(
      sourceType: ReminderSourceType.standalone,
      fireAt: DateTime.utc(2026, 12, 2),
      title: 'Test bildirimi',
    );
    expect(await db.hasUserData(), isFalse);
  });

  test('people count too', () async {
    await DriftPersonRepository(db)
        .createPerson(name: 'Ayşe', month: 1, day: 2);
    expect(await db.hasUserData(), isTrue);
  });
}
