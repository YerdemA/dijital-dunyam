import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final created = DateTime.utc(2026);

  Person person(int month, int day, {int? year}) => Person(
    id: 'p',
    name: 'Ayşe',
    month: month,
    day: day,
    year: year,
    createdAt: created,
    updatedAt: created,
  );

  test('validity: month/day ranges, 29 Feb, year bounds', () {
    bool valid(int m, int d, [int? y]) =>
        Birthdays.isValid(month: m, day: d, year: y, currentYear: 2026);
    expect(valid(1, 31), isTrue);
    expect(valid(4, 31), isFalse);
    expect(valid(2, 29), isTrue, reason: 'year unknown');
    expect(valid(2, 30), isFalse);
    expect(valid(13, 1), isFalse);
    expect(valid(0, 1), isFalse);
    expect(valid(2, 29, 2000), isTrue);
    expect(valid(2, 29, 1900), isFalse, reason: '1900 is not a leap year');
    expect(valid(2, 29, 2023), isFalse);
    expect(valid(5, 5, 1899), isFalse);
    expect(valid(5, 5, 2027), isFalse, reason: 'future year');
  });

  test('29 Feb is celebrated on 28 Feb in common years', () {
    final p = person(2, 29, year: 2004);
    expect(Birthdays.inYear(p, 2028), DateTime.utc(2028, 2, 29));
    expect(Birthdays.inYear(p, 2027), DateTime.utc(2027, 2, 28));
  });

  test('next birthday: today counts, past ones roll over', () {
    final p = person(12, 2, year: 1990);
    expect(
      Birthdays.next(p, DateTime.utc(2026, 12, 2)),
      DateTime.utc(2026, 12, 2),
    );
    expect(
      Birthdays.next(p, DateTime.utc(2026, 12, 3)),
      DateTime.utc(2027, 12, 2),
    );
    final next = Birthdays.next(p, DateTime.utc(2026, 11, 30));
    expect(Birthdays.daysBetween(DateTime.utc(2026, 11, 30), next), 2);
    expect(Birthdays.ageOn(p, next), 36);
    expect(Birthdays.ageOn(person(12, 2), next), isNull);
  });

  test('between: inclusive range, never before the birth year', () {
    final p = person(1, 15, year: 2025);
    expect(
      Birthdays.between(p, DateTime.utc(2024), DateTime.utc(2027, 1, 15)),
      [
        DateTime.utc(2025, 1, 15),
        DateTime.utc(2026, 1, 15),
        DateTime.utc(2027, 1, 15),
      ],
    );
    expect(
      Birthdays.between(
        p,
        DateTime.utc(2026, 1, 16),
        DateTime.utc(2026, 12, 31),
      ),
      isEmpty,
    );
    expect(
      Birthdays.between(
        person(1, 15),
        DateTime.utc(2026),
        DateTime.utc(2026, 2),
      ),
      [DateTime.utc(2026, 1, 15)],
    );
  });
}
