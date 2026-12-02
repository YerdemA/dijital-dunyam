import 'package:drift/drift.dart';

/// Device-local key-value preferences.
///
/// Deliberately has no `SyncColumns`: these settings describe this device
/// (theme, etc.) and are never pushed to the cloud.
@DataClassName('AppSettingRow')
class AppSettings extends Table {
  TextColumn get name => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {name};
}
