import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:flutter/foundation.dart';

/// Permission to read the phone's contacts.
enum ContactsAccess {
  granted,

  /// The system will not ask again: only the app settings can grant it.
  denied,

  /// Never asked, or asking is still possible.
  notAsked,
}

/// A birthday from the phone's address book (read only, never stored as
/// is).
@immutable
class ContactBirthday {
  const new({
    required this.contactId,
    required this.name,
    required this.month,
    required this.day,
    this.year,
  });

  final String contactId;
  final String name;
  final int month;
  final int day;

  /// `null` when the contact has no birth year.
  final int? year;

  @override
  bool operator ==(Object other) =>
      other is ContactBirthday &&
      other.contactId == contactId &&
      other.name == name &&
      other.month == month &&
      other.day == day &&
      other.year == year;

  @override
  int get hashCode => Object.hash(contactId, name, month, day, year);
}

/// The phone's address book (Android). Only read, and only when the user
/// starts an import.
abstract interface class PhoneContactsSource {
  /// Whether this platform has an address book to import from.
  bool get isAvailable;

  /// Shows the system dialog when possible.
  Future<ContactsAccess> request();

  /// Contacts with a birthday.
  Future<List<ContactBirthday>> birthdays();

  Future<void> openSettings();
}

/// A contact birthday offered for import.
@immutable
class ImportCandidate {
  const new({required this.birthday, required this.year, required this.added});

  final ContactBirthday birthday;

  /// The birth year if it can be stored ([Birthdays.isValid]), else `null`.
  final int? year;

  /// Someone with the same name and birthday is already in the app.
  final bool added;
}

abstract final class ContactImport {
  /// Contacts that can be imported, by name: impossible dates are
  /// dropped, an impossible year is left out, and contacts already in
  /// [people] (same name, ignoring case, and day) are marked.
  static List<ImportCandidate> candidates(
    List<ContactBirthday> contacts,
    List<Person> people, {
    required int currentYear,
  }) {
    String key(String name, int month, int day) =>
        '${name.trim().toLowerCase()}|$month|$day';
    final existing = {for (final p in people) key(p.name, p.month, p.day)};
    final seen = <String>{};
    final out = <ImportCandidate>[];
    for (final c in contacts) {
      final name = c.name.trim();
      if (name.isEmpty) continue;
      if (!Birthdays.isValid(
        month: c.month,
        day: c.day,
        currentYear: currentYear,
      )) {
        continue;
      }
      final k = key(name, c.month, c.day);
      // The same person in two accounts shows up twice.
      if (!seen.add(k)) continue;
      final yearValid =
          c.year != null &&
          Birthdays.isValid(
            month: c.month,
            day: c.day,
            year: c.year,
            currentYear: currentYear,
          );
      out.add(
        ImportCandidate(
          birthday: c,
          year: yearValid ? c.year : null,
          added: existing.contains(k),
        ),
      );
    }
    out.sort(
      (a, b) => a.birthday.name.toLowerCase().compareTo(
        b.birthday.name.toLowerCase(),
      ),
    );
    return out;
  }
}
