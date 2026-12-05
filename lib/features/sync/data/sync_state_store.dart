import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:drift/drift.dart';

/// Device-local sync bookkeeping in `app_settings` (never synced itself).
class SyncStateStore {
  new(this._db);

  final AppDatabase _db;

  static const String _ownerKey = 'sync.owner';
  static const String _lastKey = 'sync.lastSyncedAt';
  static const String _versionKey = 'sync.appVersion';
  static String _cursorKey(String table) => 'sync.cursor.$table';

  Future<String?> _get(String name) async => (await (_db.select(
    _db.appSettings,
  )..where((s) => s.name.equals(name))).getSingleOrNull())?.value;

  Future<void> _set(String name, String value) => _db
      .into(_db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(name: name, value: value),
      );

  /// The account the cursors belong to; another account starts over.
  Future<void> useOwner(String userId) async {
    if (await _get(_ownerKey) == userId) return;
    await _db.transaction(() async {
      await (_db.delete(
        _db.appSettings,
      )..where((s) => s.name.like('sync.%'))).go();
      await _set(_ownerKey, userId);
    });
  }

  /// After an app update everything is pulled once more: rows an older
  /// version had to skip (values it did not know) arrive now. Merging is
  /// idempotent, so the extra pull changes nothing else.
  Future<void> repullAfterUpdate(String version) async {
    final seen = await _get(_versionKey);
    if (seen == version) return;
    await _db.transaction(() async {
      if (seen != null) {
        await (_db.delete(
          _db.appSettings,
        )..where((s) => s.name.like('sync.cursor.%'))).go();
      }
      await _set(_versionKey, version);
    });
  }

  Future<SyncCursor?> cursor(String table) async {
    final raw = await _get(_cursorKey(table));
    if (raw == null) return null;
    final json = jsonDecode(raw) as Map<String, Object?>;
    return SyncCursor(at: json['at']! as String, id: json['id']! as String);
  }

  Future<void> setCursor(String table, SyncCursor cursor) =>
      _set(_cursorKey(table), jsonEncode({'at': cursor.at, 'id': cursor.id}));

  Future<DateTime?> lastSyncedAt() async {
    final raw = await _get(_lastKey);
    return raw == null ? null : DateTime.parse(raw);
  }

  Future<void> setLastSyncedAt(DateTime at) =>
      _set(_lastKey, at.toUtc().toIso8601String());
}
