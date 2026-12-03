import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The privacy policy text, bundled from `docs/legal/` (one source for the
/// app and the web page). A legal document, so it lives outside the ARB.
final privacyPolicyProvider = FutureProvider<String>(
  (ref) => rootBundle.loadString(PrivacyPolicyPage.asset),
);

/// Shows the privacy policy (Settings > Hakkında, sign-up screen).
class PrivacyPolicyPage extends ConsumerWidget {
  const new({super.key});

  static const String asset = 'docs/legal/gizlilik-politikasi.md';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = ref.watch(privacyPolicyProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.privacyPolicy)),
      body: switch (text) {
        AsyncData(:final value) => Scrollbar(
          child: SelectionArea(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.editorMaxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: MarkdownLite.render(context, value),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        AsyncError() => const SizedBox.shrink(),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// The small Markdown subset the policy uses: `#`/`##` headings, `- `
/// bullets, paragraphs and `**bold**`.
abstract final class MarkdownLite {
  static List<Widget> render(BuildContext context, String source) {
    final text = context.textTheme;
    final widgets = <Widget>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      widgets.add(_block(Text.rich(_spans(paragraph.join(' ')))));
      paragraph.clear();
    }

    for (final raw in source.split('\n')) {
      final line = raw.trimRight();
      if (line.startsWith('# ')) {
        flush();
        widgets.add(_block(Text(line.substring(2), style: text.headlineSmall)));
      } else if (line.startsWith('## ')) {
        flush();
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: _block(Text(line.substring(3), style: text.titleMedium)),
          ),
        );
      } else if (line.startsWith('- ')) {
        flush();
        widgets.add(
          _block(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(child: Text.rich(_spans(line.substring(2)))),
              ],
            ),
            gap: AppSpacing.xs,
          ),
        );
      } else if (line.isEmpty) {
        flush();
      } else {
        paragraph.add(line);
      }
    }
    flush();
    return widgets;
  }

  static Widget _block(Widget child, {double gap = AppSpacing.sm}) => Padding(
    padding: EdgeInsets.only(bottom: gap),
    child: child,
  );

  /// `a **b** c` → spans with `b` in bold.
  static TextSpan _spans(String line) {
    final parts = line.split('**');
    return TextSpan(
      children: [
        for (final (i, part) in parts.indexed)
          TextSpan(
            text: part,
            style: i.isOdd
                ? const TextStyle(fontWeight: FontWeight.w700)
                : null,
          ),
      ],
    );
  }
}
