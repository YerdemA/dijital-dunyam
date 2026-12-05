import 'package:flutter/foundation.dart';

/// Release builds write nothing to the system log (Android logcat, the
/// Windows debugger): error messages may carry personal data (Faz 13.2).
/// Called first in every entry point (app and background isolates).
void silenceReleaseLogs() {
  if (kReleaseMode) debugPrint = (message, {wrapWidth}) {};
}
