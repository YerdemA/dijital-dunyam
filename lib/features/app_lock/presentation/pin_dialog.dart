import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Keys of the PIN dialog's fields.
const ValueKey<String> pinFieldKey = ValueKey('pinDialog.pin');
const ValueKey<String> pinRepeatFieldKey = ValueKey('pinDialog.repeat');
const ValueKey<String> pinSaveKey = ValueKey('pinDialog.save');

/// Asks for a PIN: a new one typed twice ([confirm]), or the current one
/// checked with [check]. Returns the PIN, or `null` when cancelled.
Future<String?> showPinDialog(
  BuildContext context, {
  required String title,
  bool confirm = false,
  bool Function(String pin)? check,
}) => showDialog<String>(
  context: context,
  builder: (_) => _PinDialog(title: title, confirm: confirm, check: check),
);

class _PinDialog extends StatefulWidget {
  const new({required this.title, required this.confirm, this.check});

  final String title;
  final bool confirm;
  final bool Function(String pin)? check;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pin = TextEditingController();
  final _repeat = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    _repeat.dispose();
    super.dispose();
  }

  void _save() {
    final l10n = context.l10n;
    final pin = _pin.text;
    String? error;
    if (!PinHasher.isValid(pin)) {
      error = l10n.appLockPinShape;
    } else if (widget.confirm && _repeat.text != pin) {
      error = l10n.appLockPinMismatch;
    } else if (widget.check != null && !widget.check!(pin)) {
      error = l10n.appLockPinWrong;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(pin);
  }

  Widget _field(Key key, TextEditingController c, String label, bool last) =>
      TextField(
        key: key,
        controller: c,
        autofocus: !last || !widget.confirm,
        obscureText: true,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        maxLength: PinHasher.maxLength,
        decoration: InputDecoration(labelText: label),
        textInputAction: last ? TextInputAction.done : TextInputAction.next,
        onSubmitted: last ? (_) => _save() : null,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(pinFieldKey, _pin, l10n.appLockPinField, !widget.confirm),
          if (widget.confirm)
            _field(pinRepeatFieldKey, _repeat, l10n.appLockPinRepeat, true),
          if (_error case final e?)
            Text(e, style: TextStyle(color: context.colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(key: pinSaveKey, onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
