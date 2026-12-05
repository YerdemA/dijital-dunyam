import 'dart:async';

import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:dijital_dunyam/features/update/presentation/update_providers.dart';
import 'package:dijital_dunyam/features/whats_new/domain/release_notes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'whats_new.g.dart';

/// Release notes the user has not seen yet (once per app start); marks the
/// running version as seen. A fresh install sees none; an install with data
/// from before the notes existed sees everything since
/// [ReleaseNotes.firstWithoutNotes].
@Riverpod(keepAlive: true)
Future<List<ReleaseNote>> unseenReleaseNotes(Ref ref) async {
  final current = await ref.watch(currentVersionProvider.future);
  if (current == null) return const [];
  try {
    final settings = ref.read(settingsRepositoryProvider);
    final stored = await settings.loadSeenVersion();
    var seen = stored == null ? null : AppVersion.tryParse(stored);
    seen ??= await ref.read(appDatabaseProvider).hasUserData()
        ? ReleaseNotes.firstWithoutNotes
        : current;
    if (stored != '$current') await settings.saveSeenVersion('$current');
    return ReleaseNotes.unseen(
      appStringsForNotifications(),
      seen: seen,
      current: current,
    );
  } on Object catch (e) {
    debugPrint('Reading release notes state failed: $e');
    return const [];
  }
}

/// Shows the new version's notes once, in a sheet over the tabs.
class WhatsNewNotice extends ConsumerStatefulWidget {
  const new({required this.child, super.key});

  final Widget child;

  static const ValueKey<String> sheetKey = ValueKey('whatsNew.sheet');
  static const ValueKey<String> allKey = ValueKey('whatsNew.all');

  @override
  ConsumerState<WhatsNewNotice> createState() => _WhatsNewNoticeState();
}

class _WhatsNewNoticeState extends ConsumerState<WhatsNewNotice> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(
      unseenReleaseNotesProvider,
      (_, next) => _show(next.value),
      fireImmediately: true,
    );
  }

  void _show(List<ReleaseNote>? notes) {
    if (notes == null || notes.isEmpty || _shown) return;
    _shown = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            key: WhatsNewNotice.sheetKey,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  sheet.l10n.whatsNewTitle,
                  style: sheet.textTheme.titleLarge,
                ),
                for (final n in notes.take(1)) ReleaseNoteView(note: n),
                const SizedBox(height: AppSpacing.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    TextButton(
                      key: WhatsNewNotice.allKey,
                      onPressed: () {
                        Navigator.of(sheet).pop();
                        unawaited(context.push(AppRoutes.whatsNew));
                      },
                      child: Text(sheet.l10n.whatsNewAll),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.of(sheet).pop(),
                      child: Text(sheet.l10n.whatsNewClose),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// One release: its version and the lines it brought.
class ReleaseNoteView extends StatelessWidget {
  const new({required this.note, super.key});

  final ReleaseNote note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(
          top: AppSpacing.md,
          bottom: AppSpacing.xs,
        ),
        child: Text(
          context.l10n.whatsNewVersion('${note.version}'),
          style: context.textTheme.titleSmall?.copyWith(
            color: context.colorScheme.primary,
          ),
        ),
      ),
      for (final item in note.items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                size: AppSizes.iconSm,
                color: context.colorScheme.primary,
              ),
              Expanded(child: Text(item, style: context.textTheme.bodyMedium)),
            ],
          ),
        ),
    ],
  );
}

/// Every release note up to the running version (Settings > About).
class WhatsNewPage extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final current = ref.watch(currentVersionProvider).value;
    final notes = current == null
        ? ReleaseNotes.all(l10n)
        : ReleaseNotes.upTo(l10n, current);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.whatsNewTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.readableMaxWidth * 1.5,
          ),
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [for (final n in notes) ReleaseNoteView(note: n)],
          ),
        ),
      ),
    );
  }
}
