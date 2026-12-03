import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/settings/presentation/first_reminder_prompt.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Create / edit a person's birthday. Leaving with a name and a valid date
/// saves (like the other forms).
class PersonFormPage extends ConsumerStatefulWidget {
  /// [personId] `null` = new person.
  const new({required this.personId, super.key});

  final String? personId;

  static const ValueKey<String> nameKey = ValueKey('personForm.name');
  static const ValueKey<String> dayKey = ValueKey('personForm.day');
  static const ValueKey<String> monthKey = ValueKey('personForm.month');
  static const ValueKey<String> yearKey = ValueKey('personForm.year');
  static const ValueKey<String> noteKey = ValueKey('personForm.note');
  static const ValueKey<String> saveKey = ValueKey('personForm.save');
  static const ValueKey<String> menuKey = ValueKey('personForm.menu');
  static const ValueKey<String> deleteKey = ValueKey('personForm.delete');
  static ValueKey<String> reminderKey(int minutes) =>
      ValueKey('personForm.reminder.$minutes');

  /// Reminder choices (all at 09:00 local).
  static const List<int> reminderOptions = [
    Birthdays.onTheDay,
    Birthdays.dayBefore,
    Birthdays.weekBefore,
  ];

  @override
  ConsumerState<PersonFormPage> createState() => _PersonFormPageState();
}

class _PersonFormPageState extends ConsumerState<PersonFormPage> {
  late final PersonRepository _repo;

  Person? _original;
  bool _loaded = false;
  bool _missing = false;
  bool _closing = false;

  final _name = TextEditingController();
  final _year = TextEditingController();
  final _note = TextEditingController();
  late int _month;
  late int _day;
  List<int> _reminders = const [Birthdays.onTheDay];
  bool _showErrors = false;

  int get _currentYear => clock.now().year;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(personRepositoryProvider);
    final now = clock.now();
    _month = now.month;
    _day = now.day;
    final id = widget.personId;
    if (id == null) {
      _loaded = true;
    } else {
      unawaited(_load(id));
    }
  }

  Future<void> _load(String id) async {
    final person = await _repo.getPerson(id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _missing = person == null;
      _original = person;
      if (person == null) return;
      _name.text = person.name;
      _month = person.month;
      _day = person.day;
      _year.text = person.year?.toString() ?? '';
      _note.text = person.note ?? '';
      _reminders = person.reminderMinutes;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    _note.dispose();
    super.dispose();
  }

  static String? _orNull(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  int? get _yearValue => int.tryParse(_year.text.trim());

  /// Error of the year field, `null` when valid (or empty).
  String? _yearError(AppLocalizations l10n) {
    if (_year.text.trim().isEmpty) return null;
    final year = _yearValue;
    if (year == null || year < Birthdays.minYear || year > _currentYear) {
      return l10n.personYearInvalid(Birthdays.minYear, _currentYear);
    }
    if (!Birthdays.isValid(
      month: _month,
      day: _day,
      year: year,
      currentYear: _currentYear,
    )) {
      return l10n.personLeapDayInvalid;
    }
    return null;
  }

  /// Saves when valid; returns whether the form may close.
  Future<bool> _save({required bool explicit}) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      if (explicit) {
        setState(() => _showErrors = true);
        return false;
      }
      return true; // Leaving without a name discards the changes.
    }
    if (_yearError(context.l10n) != null) {
      // Never drop what was typed: show the problem instead.
      setState(() => _showErrors = true);
      return false;
    }
    final original = _original;
    if (original == null) {
      await _repo.createPerson(
        name: name,
        month: _month,
        day: _day,
        year: _yearValue,
        note: _orNull(_note.text),
        reminderMinutes: _reminders,
      );
    } else {
      final edited = original.copyWith(
        name: name,
        month: _month,
        day: _day,
        year: _yearValue,
        note: _orNull(_note.text),
        reminderMinutes: _reminders,
      );
      if (edited != original) await _repo.updatePerson(edited);
    }
    return true;
  }

  Future<void> _close({required bool explicit}) async {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final remind =
        !_missing && _name.text.trim().isNotEmpty && _reminders.isNotEmpty;
    final canClose = _missing || await _save(explicit: explicit);
    if (!canClose) {
      _closing = false;
      return;
    }
    if (remind && mounted) {
      await askNotificationsAfterFirstReminder(context, ref);
    }
    if (mounted) navigator.pop();
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final repo = _repo;
    await repo.deletePerson(original.id);
    showUndoSnackBar(
      messenger,
      message: l10n.personDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restorePerson(original.id)),
    );
    if (mounted) navigator.pop();
  }

  void _setMonth(int month) {
    setState(() {
      _month = month;
      final max = Birthdays.maxDay(month);
      if (_day > max) _day = max;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_loaded || _missing) {
      return Scaffold(
        appBar: AppBar(),
        body: _missing
            ? Center(child: Text(l10n.personNotFound))
            : const SizedBox.shrink(),
      );
    }
    final months = PersonLabels.months(l10n);
    final yearError = _yearError(l10n);

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        TextField(
          key: PersonFormPage.nameKey,
          controller: _name,
          autofocus: widget.personId == null,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: l10n.personNameLabel,
            errorText: _showErrors && _name.text.trim().isEmpty
                ? l10n.personNameRequired
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        _Section(
          label: l10n.personBirthday,
          child: Row(
            spacing: AppSpacing.md,
            children: [
              SizedBox(
                key: PersonFormPage.dayKey,
                width: AppSizes.dayFieldWidth,
                child: DropdownButtonFormField<int>(
                  // Re-created when the month clamps the day.
                  key: ValueKey(_day),
                  initialValue: _day,
                  decoration: InputDecoration(labelText: l10n.personDay),
                  items: [
                    for (var d = 1; d <= Birthdays.maxDay(_month); d++)
                      DropdownMenuItem(value: d, child: Text('$d')),
                  ],
                  onChanged: (d) => setState(() => _day = d!),
                ),
              ),
              Expanded(
                child: DropdownButtonFormField<int>(
                  key: PersonFormPage.monthKey,
                  initialValue: _month,
                  decoration: InputDecoration(labelText: l10n.personMonth),
                  items: [
                    for (var m = 1; m <= 12; m++)
                      DropdownMenuItem(value: m, child: Text(months[m - 1])),
                  ],
                  onChanged: (m) => _setMonth(m!),
                ),
              ),
            ],
          ),
        ),
        TextField(
          key: PersonFormPage.yearKey,
          controller: _year,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(4),
          ],
          decoration: InputDecoration(
            labelText: l10n.personYearLabel,
            // Complain once four digits are typed or after a save attempt.
            errorText: _showErrors || _year.text.length == 4 ? yearError : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        _Section(
          label: l10n.personReminders,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final minutes in PersonFormPage.reminderOptions)
                FilterChip(
                  key: PersonFormPage.reminderKey(minutes),
                  label: Text(
                    EventLabels.reminder(l10n, minutes, allDay: true),
                  ),
                  selected: _reminders.contains(minutes),
                  onSelected: (on) => setState(() {
                    _reminders = on
                        ? ([..._reminders, minutes]..sort())
                        : ([..._reminders]..remove(minutes));
                  }),
                ),
            ],
          ),
        ),
        TextField(
          key: PersonFormPage.noteKey,
          controller: _note,
          minLines: 3,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.personNoteLabel),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(explicit: false));
      },
      child: PageShortcuts(
        autofocus: widget.personId != null,
        onEscape: () => _close(explicit: false),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_original == null ? l10n.newPerson : l10n.editPerson),
            actions: [
              TextButton(
                key: PersonFormPage.saveKey,
                onPressed: () => _close(explicit: true),
                child: Text(l10n.save),
              ),
              if (_original != null)
                PopupMenuButton<void>(
                  key: PersonFormPage.menuKey,
                  tooltip: l10n.moreActions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: PersonFormPage.deleteKey,
                      onTap: () => unawaited(_delete()),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.personDelete),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: Scrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.editorMaxWidth,
                  ),
                  child: fields,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Text(label, style: context.textTheme.labelLarge),
        child,
      ],
    );
  }
}
