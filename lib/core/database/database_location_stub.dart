/// Web has no file system path; drift's web options are used there.
Future<String> resolveDatabasePath(String name) =>
    throw UnsupportedError('No database file path on this platform.');
