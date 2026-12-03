import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Name + type of a list. Returns `null` when cancelled.
Future<({String name, CollectionTemplate template})?> showCollectionDialog(
  BuildContext context, {
  Collection? initial,
}) {
  return showDialog(
    context: context,
    builder: (_) => _CollectionDialog(initial: initial),
  );
}

class _CollectionDialog extends StatefulWidget {
  const new({this.initial});

  final Collection? initial;

  static const ValueKey<String> nameKey = ValueKey('collectionDialog.name');

  @override
  State<_CollectionDialog> createState() => _CollectionDialogState();
}

class _CollectionDialogState extends State<_CollectionDialog> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late CollectionTemplate _template =
      widget.initial?.template ?? CollectionTemplate.book;
  bool _showError = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _showError = true);
      return;
    }
    Navigator.of(context).pop((name: name, template: _template));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isNew = widget.initial == null;
    return AlertDialog(
      title: Text(isNew ? l10n.newList : l10n.editList),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: _CollectionDialog.nameKey,
              controller: _name,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.listNameLabel,
                errorText: _showError ? l10n.listNameRequired : null,
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(l10n.listTemplateLabel, style: context.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final template in CollectionTemplate.values)
                  ChoiceChip(
                    // The avatar marks the chip; a checkmark would cover it.
                    showCheckmark: false,
                    avatar: Icon(template.icon),
                    label: Text(template.label(l10n)),
                    selected: _template == template,
                    onSelected: (_) => setState(() => _template = template),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(isNew ? l10n.create : l10n.save),
        ),
      ],
    );
  }
}
