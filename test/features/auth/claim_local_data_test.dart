import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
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

  test('guest rows join the account and are marked for upload', () async {
    await note('guest');
    await note('mine', userId: 'u1');
    await note('other', userId: 'u2');

    final changed = await db.claimLocalData('u1');

    expect(changed, 1);
    final rows = {for (final n in await db.select(db.notes).get()) n.id: n};
    expect(rows['guest']!.userId, 'u1');
    expect(rows['guest']!.isDirty, isTrue);
    // Ownership is not an edit.
    expect(rows['guest']!.updatedAt, t0);
    // Already owned: untouched (not re-uploaded).
    expect(rows['mine']!.isDirty, isFalse);
    // Another account's row waits for the user's decision.
    expect(rows['other']!.userId, 'u2');
  });

  test('rows of another account: counted, then moved', () async {
    await note('mine', userId: 'u1');
    await note('other', userId: 'u2');
    await note('third', userId: 'u3');

    expect(await db.foreignRowCount('u1'), 2);
    expect(await db.claimForeignData('u1'), 2);
    expect(await db.foreignRowCount('u1'), 0);
    final rows = await db.select(db.notes).get();
    expect(rows.map((n) => n.userId).toSet(), {'u1'});
    expect(rows.where((n) => n.id != 'mine').every((n) => n.isDirty), isTrue);
  });

  test('rows of another account: removed from this device', () async {
    const list = '33333333-3333-4333-8333-333333333333';
    await note('mine', userId: 'u1');
    await note('other', userId: 'u2');
    await db
        .into(db.collections)
        .insert(
          CollectionsCompanion.insert(
            id: const Value(list),
            name: 'Kitaplar',
            template: CollectionTemplate.book,
            userId: const Value('u2'),
          ),
        );
    await db
        .into(db.collectionItems)
        .insert(
          CollectionItemsCompanion.insert(
            collectionId: list,
            title: 'Dune',
            userId: const Value('u2'),
          ),
        );

    expect(await db.foreignRowCount('u1'), 3);
    expect(await db.deleteForeignData('u1'), 3);
    expect((await db.select(db.notes).get()).single.id, 'mine');
    expect(await db.select(db.collections).get(), isEmpty);
  });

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
