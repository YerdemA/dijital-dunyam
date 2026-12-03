import 'dart:typed_data';

import 'package:flutter/widgets.dart';

export 'cover_store_stub.dart' if (dart.library.io) 'cover_store_io.dart';

/// List item covers: images the user picks, copied into app storage.
///
/// The database stores only the file name, so moving the app folder keeps
/// covers valid. Implementations use `dart:io` (conditional export keeps
/// shared code web-safe, CLAUDE.md).
abstract interface class CoverStore {
  /// Resolves the cover directory. Call once before [image] is used.
  Future<void> init();

  /// Lets the user pick an image and stores a copy. Returns the stored file
  /// name, or `null` if the user cancelled.
  Future<String?> pickAndStore();

  /// Removes a stored cover; a missing file is ignored.
  Future<void> delete(String fileName);

  /// The stored image, or `null` when it is missing or not readable here.
  ImageProvider? image(String fileName);

  /// The stored file's bytes (for backups), or `null` when it is missing.
  Future<Uint8List?> read(String fileName);

  /// Stored files: name → last modified (sync: orphan clean-up).
  Future<Map<String, DateTime>> list();

  /// Stores [bytes] under [fileName] (restoring a backup). An existing file
  /// is kept: names are UUIDs, so the same name is the same image.
  Future<void> write(String fileName, Uint8List bytes);
}
