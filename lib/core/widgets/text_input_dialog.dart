import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Key of the field in [showTextInputDialog].
const ValueKey<String> textInputDialogFieldKey = ValueKey('textInput.field');

/// Asks for one line of text. Returns the trimmed text, or `null` when
/// cancelled (or blank, unless [allowEmpty]).
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  bool allowEmpty = false,
  int? maxLength,

  /// Several lines (Enter starts a new line; "Kaydet" saves).
  bool multiline = false,

  /// Help shown under the field.
  String? helper,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextInputDialog(
    title: title,
    label: label,
    initial: initial,
    allowEmpty: allowEmpty,
    maxLength: maxLength,
    multiline: multiline,
    helper: helper,
  ),
);

class _TextInputDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.label,
    required this.initial,
    required this.allowEmpty,
    required this.maxLength,
    required this.multiline,
    this.helper,
  });

  final String title;
  final String label;
  final String initial;
  final bool allowEmpty;
  final int? maxLength;
  final bool multiline;
  final String? helper;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _valid => widget.allowEmpty || _controller.text.trim().isNotEmpty;

  void _submit() {
    if (_valid) Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: textInputDialogFieldKey,
        controller: _controller,
        autofocus: true,
        maxLength: widget.maxLength,
        minLines: 1,
        maxLines: widget.multiline ? 5 : 1,
        keyboardType: widget.multiline ? TextInputType.multiline : null,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
          helperMaxLines: 3,
        ),
        onChanged: (_) => setState(() {}),
        onSubmitted: widget.multiline ? null : (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _valid ? _submit : null,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
