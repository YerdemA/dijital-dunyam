import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// SQLite side files that belong to the database and must move with it.
const List<String> _sideSuffixes = ['-wal', '-shm', '-journal'];

/// Path of the database file: `<application support>/<name>.sqlite`.
///
/// Up to schema v2 drift_flutter's default (the *documents* directory) was
/// used — on Windows that is the user's visible `Documents` folder, which
/// OneDrive may sync. An existing file there is moved once; if moving fails
/// the old location keeps being used so no data is lost.
Future<String> resolveDatabasePath(String name) async {
  final supportDir = (await getApplicationSupportDirectory()).path;
  final legacyDir = (await getApplicationDocumentsDirectory()).path;
  return await relocateLegacyDatabase(
    name: name,
    targetDir: supportDir,
    legacyDir: legacyDir,
  );
}

/// Returns the path to open, moving `<legacyDir>/<name>.sqlite` (and its
/// side files) to [targetDir] if the target does not exist yet.
@visibleForTesting
Future<String> relocateLegacyDatabase({
  required String name,
  required String targetDir,
  required String legacyDir,
}) async {
  final target = File(p.join(targetDir, '$name.sqlite'));
  final legacy = File(p.join(legacyDir, '$name.sqlite'));

  if (p.equals(target.path, legacy.path) ||
      target.existsSync() ||
      !legacy.existsSync()) {
    await Directory(targetDir).create(recursive: true);
    return target.path;
  }

  try {
    await Directory(targetDir).create(recursive: true);
    // Side files first: if the main file then fails to move, the legacy
    // database is incomplete, so move them back.
    final moved = <(File, String)>[];
    try {
      for (final suffix in _sideSuffixes) {
        final side = File('${legacy.path}$suffix');
        if (side.existsSync()) {
          await _move(side, '${target.path}$suffix');
          moved.add((File('${target.path}$suffix'), side.path));
        }
      }
      await _move(legacy, target.path);
    } on Object {
      for (final (file, originalPath) in moved) {
        await _move(file, originalPath);
      }
      rethrow;
    }
    debugPrint('Database moved to ${target.path}');
    return target.path;
  } on Object catch (e) {
    debugPrint('Database move failed, using the old location: $e');
    // A half-copied target must not win on the next start.
    if (legacy.existsSync() && target.existsSync()) {
      try {
        await target.delete();
      } on Object catch (e) {
        debugPrint('Could not remove partial database copy: $e');
      }
    }
    return legacy.path;
  }
}

/// Rename, falling back to copy + delete across volumes.
Future<void> _move(File file, String to) async {
  try {
    await file.rename(to);
  } on FileSystemException {
    await file.copy(to);
    await file.delete();
  }
}
