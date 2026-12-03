import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  final t0 = DateTime.utc(2026, 12, 3, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });
  tearDown(() => db.close());

  Future<void> note(String id, {String? userId, bool dirty = false}) => db
      .into(db.notes)
      .insert(
        NotesCompanion.insert(
          id: Value(id),
          title: Value(id),
          userId: Value(userId),
          isDirty: Value(dirty),
          updatedAt: Value(t0),
        ),
      );

  test(
    'guest and other rows join the account and are marked for upload',
    () async {
      await note('guest');
      await note('mine', userId: 'u1');
      await note('other', userId: 'u2');

      final changed = await db.claimLocalData('u1');

      expect(changed, 2);
      final rows = {for (final n in await db.select(db.notes).get()) n.id: n};
      expect(rows.values.map((n) => n.userId).toSet(), {'u1'});
      expect(rows['guest']!.isDirty, isTrue);
      expect(rows['other']!.isDirty, isTrue);
      // Already owned: untouched (not re-uploaded).
      expect(rows['mine']!.isDirty, isFalse);
      // Ownership is not an edit.
      expect(rows['guest']!.updatedAt, t0);
    },
  );

  test('covers every synced table and is idempotent', () async {
    await note('guest');
    await db
        .into(db.tags)
        .insert(TagsCompanion.insert(name: 'Ev', nameKey: 'ev'));

    expect(await db.claimLocalData('u1'), 2);
    expect(await db.claimLocalData('u1'), 0);
    expect(
      db.syncedTables.map((t) => t.actualTableName),
      isNot(contains('app_settings')),
    );
  });
}
