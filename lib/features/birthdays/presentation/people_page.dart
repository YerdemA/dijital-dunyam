import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_providers.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// People ordered by their next birthday: days left and the age they turn.
class PeoplePage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> newPersonKey = ValueKey('people.new');
  static const ValueKey<String> importKey = ValueKey('people.import');
  static const ValueKey<String> emptyImportKey = ValueKey(
    'people.import.empty',
  );
  static ValueKey<String> tileKey(String id) => ValueKey('people.tile.$id');

  Future<void> _create(BuildContext context) async {
    await GoRouter.of(context).push(AppRoutes.newPerson);
  }

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Person person,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(personRepositoryProvider);
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final delete = await showMenu<bool>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: true,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.personDelete),
          ),
        ),
      ],
    );
    if (delete != true) return;
    await repo.deletePerson(person.id);
    showUndoSnackBar(
      messenger,
      message: l10n.personDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restorePerson(person.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final people = ref.watch(peopleProvider);
    final today = CalendarView.dayOf(clock.now(), tz.local);
    final canImport = ref.watch(phoneContactsSourceProvider).isAvailable;
    void import() =>
        unawaited(GoRouter.of(context).push(AppRoutes.importContacts));

    return PageShortcuts(
      onNew: () => _create(context),
      onEscape: () => Navigator.of(context).maybePop(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryPeopleTitle),
          actions: [
            if (canImport)
              IconButton(
                key: importKey,
                tooltip: l10n.contactsImport,
                icon: const Icon(Icons.contacts_outlined),
                onPressed: import,
              ),
            IconButton(
              key: newPersonKey,
              tooltip: l10n.newPerson,
              icon: const Icon(Icons.person_add_alt_outlined),
              onPressed: () => _create(context),
            ),
          ],
        ),
        body: switch (people) {
          AsyncData(value: final list) when list.isEmpty => EmptyState(
            icon: Icons.cake_outlined,
            message: l10n.peopleEmptyMessage,
            accentColor: context.colors.birthdays,
            actionLabel: l10n.emptyAddFirst,
            onAction: () => _create(context),
            secondaryActionLabel: canImport ? l10n.contactsImport : null,
            onSecondaryAction: canImport ? import : null,
            secondaryActionKey: emptyImportKey,
          ),
          AsyncData(value: final list) => Scrollbar(
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxxl * 2),
              children: [
                for (final entry in upcomingBirthdays(list, today))
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSizes.editorMaxWidth,
                      ),
                      child: _PersonTile(
                        key: tileKey(entry.person.id),
                        entry: entry,
                        onTap: () =>
                            GoRouter.of(context)
                                .push(AppRoutes.person(entry.person.id)),
                        onMenu: (position) =>
                            _openMenu(context, ref, entry.person, position),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          AsyncError(:final error) => Center(child: Text('$error')),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const new({
    required this.entry,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final UpcomingBirthday entry;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.birthdays;
    final person = entry.person;
    final isToday = entry.days == 0;
    final initial = person.name.characters.first.toUpperCase();

    return GestureDetector(
      onSecondaryTapDown: (d) => onMenu(d.globalPosition),
      onLongPressStart: (d) => onMenu(d.globalPosition),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: accent.withValues(alpha: 0.15),
          foregroundColor: accent,
          child: isToday ? const Icon(Icons.cake) : Text(initial),
        ),
        title: Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          PersonLabels.upcoming(l10n, person, entry.date, today: isToday),
        ),
        trailing: Text(
          PersonLabels.countdown(l10n, entry.days),
          style: context.textTheme.labelLarge?.copyWith(
            color: isToday ? accent : context.colorScheme.onSurfaceVariant,
            fontWeight: isToday ? FontWeight.w600 : null,
          ),
        ),
      ),
    );
  }
}
