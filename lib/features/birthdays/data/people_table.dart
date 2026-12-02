// Drift's CHECK idiom refers to the column getter inside its own definition.
// ignore_for_file: recursive_getters

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:drift/drift.dart';

@DataClassName('PersonRow')
class People extends Table with SyncColumns {
  TextColumn get name => text()();
  IntColumn get month => integer().check(month.isBetweenValues(1, 12))();
  IntColumn get day => integer().check(day.isBetweenValues(1, 31))();
  IntColumn get year => integer().nullable()();
  TextColumn get note => text().nullable()();

  /// `SearchText.of(name, note)`; see core/utils (global search, Faz 5).
  TextColumn get searchText => text().withDefault(const Constant(''))();
}
