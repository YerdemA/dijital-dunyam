import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// New record id (UUID v4).
///
/// Public because drift copies `clientDefault` expressions into the
/// generated database file.
String newId() => _uuid.v4();

/// Current time in UTC. All timestamps are stored in UTC (CLAUDE.md).
DateTime nowUtc() => clock.now().toUtc();

/// Common columns of every syncable table (CLAUDE.md "Ortak alanlar").
///
/// * `id` — UUID v4 generated on the device (primary key)
/// * `createdAt` / `updatedAt` — UTC
/// * `deletedAt` — soft delete; queries must filter `deletedAt IS NULL`
/// * `userId` — set when the user signs in (Faz 6)
/// * `isDirty` — not yet pushed to the cloud
mixin SyncColumns on Table {
  TextColumn get id => text().clientDefault(newId)();
  DateTimeColumn get createdAt => dateTime().clientDefault(nowUtc)();
  DateTimeColumn get updatedAt => dateTime().clientDefault(nowUtc)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
  TextColumn get userId => text().nullable()();

  /// Project this record belongs to, or `null` for personal records.
  TextColumn get projectId => text().nullable()();
  BoolColumn get isDirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
