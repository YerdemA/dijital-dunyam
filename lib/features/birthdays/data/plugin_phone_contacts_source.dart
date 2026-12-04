import 'package:dijital_dunyam/features/birthdays/domain/phone_contacts.dart';
import 'package:flutter_contacts/flutter_contacts.dart' as fc;

/// [PhoneContactsSource] with flutter_contacts (Android; iOS and macOS
/// supported by the plugin too).
// TODO(ios): add NSContactsUsageDescription to Info.plist and enable
// AppPlatform.supportsPhoneContacts.
// TODO(macos): needs the com.apple.security.personal-information.addressbook
// entitlement.
class PluginPhoneContactsSource implements PhoneContactsSource {
  const new();

  @override
  bool get isAvailable => true;

  @override
  Future<ContactsAccess> request() async {
    final status = await fc.FlutterContacts.permissions.request(
      fc.PermissionType.read,
    );
    return switch (status) {
      fc.PermissionStatus.granted ||
      fc.PermissionStatus.limited => ContactsAccess.granted,
      fc.PermissionStatus.notDetermined => ContactsAccess.notAsked,
      fc.PermissionStatus.denied => ContactsAccess.notAsked,
      fc.PermissionStatus.permanentlyDenied ||
      fc.PermissionStatus.restricted => ContactsAccess.denied,
    };
  }

  @override
  Future<List<ContactBirthday>> birthdays() async {
    final contacts = await fc.FlutterContacts.getAll(
      properties: {fc.ContactProperty.name, fc.ContactProperty.event},
    );
    return [
      for (final c in contacts)
        for (final e in c.events)
          if (e.label.label == fc.EventLabel.birthday)
            ContactBirthday(
              contactId: c.id ?? '',
              name: c.displayName ?? '',
              month: e.month,
              day: e.day,
              year: e.year,
            ),
    ];
  }

  @override
  Future<void> openSettings() => fc.FlutterContacts.permissions.openSettings();
}

/// No address book (Windows, web).
class NoPhoneContactsSource implements PhoneContactsSource {
  const new();

  @override
  bool get isAvailable => false;

  @override
  Future<ContactsAccess> request() async => ContactsAccess.denied;

  @override
  Future<List<ContactBirthday>> birthdays() async => const [];

  @override
  Future<void> openSettings() async {}
}
