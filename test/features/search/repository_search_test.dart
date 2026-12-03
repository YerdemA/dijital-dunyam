import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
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

  group('people', () {
    test('name and note, Turkish-insensitive, every term', () async {
      final repo = DriftPersonRepository(db);
      await repo.createPerson(name: 'Ayşe Yılmaz', month: 5, day: 1);
      await repo.createPerson(
        name: 'Deniz',
        month: 6,
        day: 2,
        note: 'İş arkadaşı',
      );
      final deleted = await repo.createPerson(
        name: 'Ayşegül',
        month: 1,
        day: 1,
      );
      await repo.deletePerson(deleted.id);

      Future<List<String>> names(String q) async => [
        for (final p in await repo.searchPeople(q).first) p.name,
      ];
      expect(await names('ayse'), ['Ayşe Yılmaz']);
      expect(await names('YILMAZ ayşe'), ['Ayşe Yılmaz']);
      expect(await names('ayse deniz'), isEmpty);
      expect(await names('is ark'), ['Deniz']);
      expect(await names('  '), isEmpty);
      expect(await names('%'), isEmpty);
    });
  });

  group('routines', () {
    test('by name, updates live', () async {
      final repo = DriftRoutineRepository(db);
      final stream = repo.searchRoutines('su');
      final first = expectLater(
        stream.map((r) => [for (final x in r) x.name]),
        emitsInOrder([
          isEmpty,
          ['Su iç'],
        ]),
      );
      await Future<void>.delayed(Duration.zero);
      await repo.createRoutine(
        name: 'Su iç',
        startDate: DateTime.utc(2026, 12),
      );
      await repo.createRoutine(
        name: 'Kitap oku',
        startDate: DateTime.utc(2026, 12),
      );
      await first;
    });
  });

  group('events', () {
    test('title and note, latest start first', () async {
      final repo = DriftEventRepository(db);
      Future<void> add(String title, int day, {String? note}) =>
          repo.createEvent(
            title: title,
            allDay: false,
            start: DateTime.utc(2026, 12, day, 9),
            end: DateTime.utc(2026, 12, day, 10),
            note: note,
          );
      await add('Dişçi kontrolü', 3);
      await add('Toplantı', 10, note: 'dişçi sonrası');
      await add('Koşu', 5);
      final titles = [
        for (final e in await repo.searchEvents('DISCI').first) e.title,
      ];
      expect(titles, ['Toplantı', 'Dişçi kontrolü']);
    });
  });

  group('list items', () {
    test('across lists; items of a deleted list are hidden', () async {
      final repo = DriftCollectionRepository(db);
      final books = await repo.createCollection(
        name: 'Kitaplar',
        template: CollectionTemplate.book,
      );
      final films = await repo.createCollection(
        name: 'Filmler',
        template: CollectionTemplate.movie,
      );
      await repo.createItem(
        collectionId: books.id,
        title: 'Simyacı',
        subtitle: 'Paulo Coelho',
      );
      await repo.createItem(collectionId: films.id, title: 'Şimdi Kıyamet');
      await repo.createItem(
        collectionId: films.id,
        title: 'Yüzüklerin Efendisi',
      );

      Future<List<String>> titles(String q) async =>
          [for (final i in await repo.searchItems(q).first) i.title]..sort();
      expect(await titles('sim'), ['Simyacı', 'Şimdi Kıyamet']);
      expect(await titles('coelho'), ['Simyacı']);

      await repo.deleteCollection(films.id);
      expect(await titles('sim'), ['Simyacı']);
    });
  });

  group('tables', () {
    test('name and cell texts; a cleared cell is no longer found', () async {
      final repo = DriftGridRepository(db);
      final grid = await repo.createGrid(
        name: '9-A Ders programı',
        kind: GridKind.lessons,
        rows: ['1. ders', '2. ders'],
        columns: ['Pazartesi', 'Salı'],
      );
      Future<int> hits(String q) async =>
          (await repo.searchGrids(q).first).length;

      expect(await hits('ders programi'), 1);
      expect(await hits('matematik'), 0);
      expect(await hits('pazartesi'), 0, reason: 'line labels are not keys');

      final r = grid.rows.first.id;
      final c = grid.columns.first.id;
      await repo.setCell(grid.id, r, c, text: 'Matematik');
      expect(await hits('MATEMATİK'), 1);

      await repo.renameGrid(grid.id, '9-B');
      expect(await hits('matematik 9-b'), 1);

      await repo.setCell(grid.id, r, c, text: '');
      expect(await hits('matematik'), 0);

      await repo.setCell(grid.id, r, c, text: 'Fizik');
      final removed = await repo.removeLine(grid.id, GridAxis.row, r);
      expect(await hits('fizik'), 0, reason: 'its row was removed');
      await repo.restoreLine(grid.id, GridAxis.row, grid.rows.first, removed);
      expect(await hits('fizik'), 1);

      await repo.deleteGrid(grid.id);
      expect(await hits('fizik'), 0);
    });
  });
}
