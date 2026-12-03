import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Shows "[message] · Geri al" (CLAUDE.md: deletes use undo, not a
/// confirmation dialog). Replaces a snackbar that is already visible.
void showUndoSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String undoLabel,
  required VoidCallback onUndo,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: AppDurations.undoWindow,
        // An action would otherwise keep the snackbar until dismissed.
        persist: false,
        action: SnackBarAction(label: undoLabel, onPressed: onUndo),
      ),
    );
}
