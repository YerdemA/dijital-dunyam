import 'dart:typed_data';

/// Why a file could not be read as a backup.
enum BackupError {
  /// Not a Dijital Dünyam backup, or damaged.
  invalid,

  /// Made by a newer app version (format or database schema).
  newerVersion,
}

/// A file that is not a usable backup.
class BackupFormatException implements Exception {
  const new(this.error, [this.detail]);

  final BackupError error;

  /// Developer-facing reason (logs only).
  final String? detail;

  @override
  String toString() => 'BackupFormatException($error, $detail)';
}

/// A backup file that was read and checked, ready to restore.
class BackupFile {
  const new({
    required this.exportedAt,
    required this.itemCount,
    required this.coverCount,
    required this.data,
  });

  /// When the backup was made (UTC).
  final DateTime exportedAt;

  /// Live top-level records (notes, list items, events, people, routines,
  /// tables): what the user would call "their things".
  final int itemCount;
  final int coverCount;

  /// The decoded file; only the repository reads it.
  final Map<String, Object?> data;
}

/// What a restore changed.
class RestoreResult {
  const new({required this.added, required this.updated, required this.covers});

  /// Rows that were not on this device.
  final int added;

  /// Rows whose backup copy was newer than the local one.
  final int updated;

  /// Cover images written.
  final int covers;

  bool get changedNothing => added == 0 && updated == 0 && covers == 0;
}

/// Whole-database backup to a single JSON file (no account needed).
///
/// Restoring merges: rows are matched by id and the newer `updatedAt` wins;
/// nothing local is removed. Device settings are not part of a backup.
abstract interface class BackupRepository {
  /// Every syncable row (soft-deleted ones too, so a later delete wins on
  /// merge) and the covers of live list items, as UTF-8 JSON.
  Future<Uint8List> export();

  /// Reads and checks [bytes]. Throws [BackupFormatException].
  BackupFile read(Uint8List bytes);

  /// Merges [backup] into the database and the cover folder.
  Future<RestoreResult> restore(BackupFile backup);
}
