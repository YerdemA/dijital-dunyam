import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum ForeignDataChoice { move, remove }

/// Asks what to do with rows another account left on this device and does
/// it. Does nothing when there are none. Returns the choice (or `null`).
Future<ForeignDataChoice?> resolveForeignData(
  BuildContext context,
  WidgetRef ref,
  String userId,
) async {
  final foreign = ref.read(foreignDataProvider);
  final count = await foreign.count(userId);
  if (count == 0 || !context.mounted) return null;

  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final choice = await showDialog<ForeignDataChoice>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: Text(l10n.foreignDataTitle),
      content: Text(l10n.foreignDataBody(count)),
      actions: [
        TextButton(
          key: ForeignDataKeys.remove,
          onPressed: () => Navigator.of(context).pop(ForeignDataChoice.remove),
          child: Text(l10n.foreignDataRemove),
        ),
        FilledButton(
          key: ForeignDataKeys.move,
          onPressed: () => Navigator.of(context).pop(ForeignDataChoice.move),
          child: Text(l10n.foreignDataMove),
        ),
      ],
    ),
  );
  switch (choice) {
    case ForeignDataChoice.move:
      await foreign.move(userId);
      ref.read(syncControllerProvider.notifier).requestSync();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.foreignDataMoved)));
    case ForeignDataChoice.remove:
      await foreign.remove(userId);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.foreignDataRemoved)));
    case null:
      break;
  }
  return choice;
}

abstract final class ForeignDataKeys {
  static const ValueKey<String> move = ValueKey('foreignData.move');
  static const ValueKey<String> remove = ValueKey('foreignData.remove');
  static const ValueKey<String> tile = ValueKey('foreignData.tile');
}
