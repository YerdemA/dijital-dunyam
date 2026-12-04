import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/data/plugin_phone_contacts_source.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/phone_contacts.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'birthdays_providers.g.dart';

@Riverpod(keepAlive: true)
PersonRepository personRepository(Ref ref) =>
    DriftPersonRepository(ref.watch(appDatabaseProvider));

@Riverpod(keepAlive: true)
PhoneContactsSource phoneContactsSource(Ref ref) =>
    AppPlatform.supportsPhoneContacts
    ? const PluginPhoneContactsSource()
    : const NoPhoneContactsSource();
