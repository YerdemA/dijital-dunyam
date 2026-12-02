/// Where the SQLite file lives on native platforms.
///
/// The implementation uses `dart:io` and `path_provider`; the conditional
/// export keeps shared code web-safe (CLAUDE.md).
library;

export 'database_location_stub.dart'
    if (dart.library.io) 'database_location_io.dart';
