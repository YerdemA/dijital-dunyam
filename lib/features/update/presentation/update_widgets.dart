import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:dijital_dunyam/features/update/presentation/update_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

abstract final class UpdateKeys {
  static const ValueKey<String> versionTile = ValueKey('update.versionTile');
  static const ValueKey<String> download = ValueKey('update.download');
}

/// Shows "a new version is out" once per start when one is found; wraps
/// the app shell.
class UpdateNotice extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<UpdateNotice> createState() => _UpdateNoticeState();
}

class _UpdateNoticeState extends ConsumerState<UpdateNotice> {
  @override
  void initState() {
    super.initState();
    ref.listenManual(
      availableUpdateProvider,
      (_, next) => _show(next.value),
      fireImmediately: true,
    );
  }

  void _show(AppRelease? release) {
    if (release == null || ref.read(updateNoticeShownProvider)) return;
    ref.read(updateNoticeShownProvider.notifier).markShown();
    // Not during build / initState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final l10n = context.l10n;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.updateAvailable('${release.version}')),
          duration: AppDurations.noticeWindow,
          action: SnackBarAction(
            label: l10n.updateDownload,
            onPressed: () =>
                unawaited(ref.read(linkOpenerProvider)(release.pageUrl)),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Settings > Hakkında: the running version and, if any, the newer one.
class AppVersionTile extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(currentVersionProvider).value;
    if (version == null) return const SizedBox.shrink();
    final update = ref.watch(availableUpdateProvider).value;
    final l10n = context.l10n;
    return ListTile(
      key: UpdateKeys.versionTile,
      leading: const Icon(Icons.info_outline),
      title: Text(l10n.aboutVersion),
      subtitle: Text(
        update == null
            ? '$version'
            : l10n.updateAvailableTile('$version', '${update.version}'),
      ),
      trailing: update == null
          ? null
          : FilledButton.tonal(
              key: UpdateKeys.download,
              onPressed: () =>
                  unawaited(ref.read(linkOpenerProvider)(update.pageUrl)),
              child: Text(l10n.updateDownload),
            ),
    );
  }
}
