import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/domain/phone_contacts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Picks birthdays from the phone's address book and adds the chosen ones
/// (with the default reminder). Asks for the contacts permission first.
class ContactImportPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> allowKey = ValueKey('contacts.allow');
  static const ValueKey<String> settingsKey = ValueKey('contacts.settings');
  static const ValueKey<String> addKey = ValueKey('contacts.add');
  static const ValueKey<String> selectAllKey = ValueKey('contacts.all');
  static ValueKey<String> rowKey(String id) => ValueKey('contacts.row.$id');

  @override
  ConsumerState<ContactImportPage> createState() => _ContactImportPageState();
}

enum _Stage { loading, needsPermission, blocked, ready, failed }

class _ContactImportPageState extends ConsumerState<ContactImportPage> {
  _Stage _stage = _Stage.loading;
  List<ImportCandidate> _candidates = const [];
  final Set<String> _selected = {};
  bool _saving = false;

  /// Back from the app settings: the permission may be granted now.
  late final AppLifecycleListener _lifecycle;

  AppLifecycleListener _listen() => AppLifecycleListener(
    onResume: () {
      if (_stage == _Stage.blocked) unawaited(_load());
    },
  );

  String _id(ImportCandidate c) =>
      '${c.birthday.contactId}|${c.birthday.month}|${c.birthday.day}';

  @override
  void initState() {
    super.initState();
    _lifecycle = _listen();
    unawaited(_load());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _stage = _Stage.loading);
    try {
      final source = ref.read(phoneContactsSourceProvider);
      final access = await source.request();
      if (!mounted) return;
      if (access != ContactsAccess.granted) {
        setState(
          () => _stage = access == ContactsAccess.denied
              ? _Stage.blocked
              : _Stage.needsPermission,
        );
        return;
      }
      final contacts = await source.birthdays();
      final people = await ref.read(personRepositoryProvider).getPeople();
      final candidates = ContactImport.candidates(
        contacts,
        people,
        currentYear: clock.now().year,
      );
      if (!mounted) return;
      setState(() {
        _candidates = candidates;
        _selected
          ..clear()
          ..addAll([
            for (final c in candidates)
              if (!c.added) _id(c),
          ]);
        _stage = _Stage.ready;
      });
    } on Object catch (e, s) {
      debugPrint('Contacts import failed: $e\n$s');
      if (mounted) setState(() => _stage = _Stage.failed);
    }
  }

  Future<void> _add() async {
    if (_saving || _selected.isEmpty) return;
    setState(() => _saving = true);
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final repo = ref.read(personRepositoryProvider);
    var added = 0;
    try {
      for (final c in _candidates) {
        if (c.added || !_selected.contains(_id(c))) continue;
        await repo.createPerson(
          name: c.birthday.name.trim(),
          month: c.birthday.month,
          day: c.birthday.day,
          year: c.year,
        );
        added++;
      }
    } on Object catch (e, s) {
      debugPrint('Adding contact birthdays failed: $e\n$s');
    }
    messenger.showSnackBar(SnackBar(content: Text(l10n.contactsAdded(added))));
    if (mounted) await navigator.maybePop();
  }

  List<ImportCandidate> get _open => [
    for (final c in _candidates)
      if (!c.added) c,
  ];

  void _toggleAll() {
    final all = _open.every((c) => _selected.contains(_id(c)));
    setState(() {
      if (all) {
        _selected.clear();
      } else {
        _selected.addAll(_open.map(_id));
      }
    });
  }

  String _date(ImportCandidate c) {
    final l10n = context.l10n;
    final b = c.birthday;
    final date = DateTime(c.year ?? 2024, b.month, b.day);
    return c.year == null
        ? DateFormat.MMMMd(l10n.localeName).format(date)
        : DateFormat.yMMMMd(l10n.localeName).format(date);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = _open;
    final allSelected =
        open.isNotEmpty && open.every((c) => _selected.contains(_id(c)));
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.contactsImport),
        actions: [
          if (_stage == _Stage.ready && open.isNotEmpty)
            TextButton(
              key: ContactImportPage.selectAllKey,
              onPressed: _toggleAll,
              child: Text(
                allSelected ? l10n.contactsSelectNone : l10n.contactsSelectAll,
              ),
            ),
        ],
      ),
      body: switch (_stage) {
        _Stage.loading => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: AppSpacing.lg),
              Text(l10n.contactsLoading),
            ],
          ),
        ),
        _Stage.needsPermission || _Stage.blocked => _Permission(
          blocked: _stage == _Stage.blocked,
          onAllow: _load,
          onSettings: () =>
              unawaited(ref.read(phoneContactsSourceProvider).openSettings()),
        ),
        _Stage.failed => EmptyState(
          icon: Icons.error_outline,
          message: l10n.contactsFailed,
          accentColor: context.colors.birthdays,
        ),
        _Stage.ready when _candidates.isEmpty => EmptyState(
          icon: Icons.contacts_outlined,
          message: l10n.contactsNone,
          accentColor: context.colors.birthdays,
        ),
        _Stage.ready => Scrollbar(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxxl * 2),
            children: [
              for (final c in _candidates)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.editorMaxWidth,
                    ),
                    child: CheckboxListTile(
                      key: ContactImportPage.rowKey(_id(c)),
                      value: c.added || _selected.contains(_id(c)),
                      onChanged: c.added || _saving
                          ? null
                          : (v) => setState(() {
                              if (v ?? false) {
                                _selected.add(_id(c));
                              } else {
                                _selected.remove(_id(c));
                              }
                            }),
                      title: Text(c.birthday.name.trim()),
                      subtitle: Text(
                        c.added
                            ? '${_date(c)} · ${l10n.contactsAlreadyAdded}'
                            : _date(c),
                      ),
                      secondary: Icon(
                        Icons.cake_outlined,
                        color: context.colors.birthdays,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      },
      floatingActionButton: _stage == _Stage.ready && open.isNotEmpty
          ? FloatingActionButton.extended(
              key: ContactImportPage.addKey,
              onPressed: _selected.isEmpty || _saving ? null : _add,
              icon: const Icon(Icons.check),
              label: Text(l10n.contactsAddSelected(_selected.length)),
            )
          : null,
    );
  }
}

class _Permission extends StatelessWidget {
  const new({
    required this.blocked,
    required this.onAllow,
    required this.onSettings,
  });

  final bool blocked;
  final VoidCallback onAllow;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.readableMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.contacts_outlined,
                size: AppSizes.emptyStateIcon,
                color: context.colors.birthdays,
              ),
              const SizedBox(height: AppSpacing.lg),
              Text(
                l10n.contactsPermissionTitle,
                style: context.textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(l10n.contactsPermissionBody, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.xl),
              if (blocked)
                FilledButton(
                  key: ContactImportPage.settingsKey,
                  onPressed: onSettings,
                  child: Text(l10n.contactsOpenSettings),
                )
              else
                FilledButton(
                  key: ContactImportPage.allowKey,
                  onPressed: onAllow,
                  child: Text(l10n.contactsAllow),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
