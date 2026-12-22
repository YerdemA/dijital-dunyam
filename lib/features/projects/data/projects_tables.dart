import 'package:drift/drift.dart';

/// Project membership cached on this device. Shared module records carry
/// `project_id` in their normal sync tables; project access itself uses RPCs.
class Projects extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get role => text().withDefault(const Constant('owner'))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Share codes are kept only on the device that created the project.
/// The cloud stores their one-way hashes, never these values.
class ProjectSecrets extends Table {
  TextColumn get projectId => text().references(Projects, #id)();
  TextColumn get readCode => text()();
  TextColumn get editCode => text()();

  @override
  Set<Column<Object>> get primaryKey => {projectId};
}
