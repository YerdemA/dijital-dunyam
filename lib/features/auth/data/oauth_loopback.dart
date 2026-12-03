// The real server needs dart:io; web builds get a stub (CLAUDE.md: shared
// code does not import dart:io).
export 'oauth_loopback_stub.dart' if (dart.library.io) 'oauth_loopback_io.dart';
