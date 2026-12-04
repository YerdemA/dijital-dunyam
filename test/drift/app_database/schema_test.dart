import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

/// Schema guard for the latest version (see migration_test.dart for steps).
///
/// When `schemaVersion` is bumped, `dart run drift_dev make-migrations`
/// generates step-by-step migration tests next to this file (it needs at
/// least two versions in `drift_schemas/`). Those tests are mandatory.
void main() {
  test('schemaVersion matches the latest committed snapshot', () {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);
    expect(db.schemaVersion, 10);
  });

  test(
    'a freshly created database matches the Dart table definitions',
    () async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      addTearDown(db.close);
      await db.validateDatabaseSchema();
    },
  );
}
