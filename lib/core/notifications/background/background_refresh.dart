/// Periodic background refresh of the notification window.
///
/// The implementation uses workmanager, which imports `dart:io`; the
/// conditional export keeps shared code web-safe (CLAUDE.md).
library;

export 'background_refresh_stub.dart'
    if (dart.library.io) 'background_refresh_io.dart';
