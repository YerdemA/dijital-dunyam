import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/update/presentation/update_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

abstract final class FeedbackKeys {
  static const ValueKey<String> mail = ValueKey('feedback.mail');
  static const ValueKey<String> issue = ValueKey('feedback.issue');
}

/// Settings > Hakkında: write to the developer, or report a bug on GitHub.
class FeedbackTiles extends ConsumerWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          key: FeedbackKeys.mail,
          leading: const Icon(Icons.mail_outline),
          title: Text(l10n.feedbackSend),
          subtitle: Text(l10n.feedbackSendSubtitle),
          onTap: () => unawaited(_mail(context, ref)),
        ),
        ListTile(
          key: FeedbackKeys.issue,
          leading: const Icon(Icons.bug_report_outlined),
          title: Text(l10n.feedbackIssue),
          subtitle: Text(l10n.feedbackIssueSubtitle),
          trailing: const Icon(Icons.open_in_new),
          onTap: () =>
              unawaited(ref.read(linkOpenerProvider)(AppLinks.newIssue)),
        ),
      ],
    );
  }

  Future<void> _mail(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final version = await ref.read(currentVersionProvider.future);
    // Only the app version and platform: no account or device details.
    final opened = await ref.read(linkOpenerProvider)(
      AppLinks.feedbackMail(
        subject: l10n.feedbackMailSubject,
        body: l10n.feedbackMailBody('${version ?? '?'}', AppPlatform.name),
      ),
    );
    if (opened) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(l10n.feedbackNoMailApp(AppLinks.contactEmail)),
        action: SnackBarAction(
          label: l10n.feedbackCopyAddress,
          onPressed: () => unawaited(
            Clipboard.setData(const ClipboardData(text: AppLinks.contactEmail)),
          ),
        ),
      ),
    );
  }
}
