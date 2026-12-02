import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'birthdays_providers.g.dart';

@Riverpod(keepAlive: true)
PersonRepository personRepository(Ref ref) =>
    DriftPersonRepository(ref.watch(appDatabaseProvider));
