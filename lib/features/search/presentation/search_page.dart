import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_labels.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_preview.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_labels.dart';
import 'package:dijital_dunyam/features/search/presentation/search_providers.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Global search over notes, tasks, events, routines, birthdays, list items
/// and tables (Turkish-insensitive, every word must match). Results are grouped
/// by module; a tap opens the record.
class SearchPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> fieldKey = ValueKey('search.field');
  static const ValueKey<String> clearKey = ValueKey('search.clear');
  static ValueKey<String> groupKey(String name) => ValueKey('search.$name');
  static ValueKey<String> resultKey(String id) => ValueKey('search.result.$id');

  /// Typing pause before the query runs.
  static const Duration debounce = Duration(milliseconds: 200);

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(SearchPage.debounce, () {
      if (mounted) setState(() => _query = text.trim());
    });
    // Shows / hides the clear button at once.
    setState(() {});
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() => _query = '');
  }

  void _open(String location) => unawaited(GoRouter.of(context).push(location));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return PageShortcuts(
      autofocus: false,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
            key: SearchPage.fieldKey,
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onChanged: _onChanged,
            onSubmitted: (text) {
              _debounce?.cancel();
              setState(() => _query = text.trim());
            },
            decoration: InputDecoration(
              hintText: l10n.searchHint,
              border: InputBorder.none,
            ),
          ),
          actions: [
            if (_controller.text.isNotEmpty)
              IconButton(
                key: SearchPage.clearKey,
                tooltip: l10n.searchClear,
                icon: const Icon(Icons.close),
                onPressed: _clear,
              ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        body: _query.isEmpty
            ? _Message(icon: Icons.search, text: l10n.searchPrompt)
            : _Results(query: _query, onOpen: _open),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const new({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final muted = context.colorScheme.onSurfaceVariant;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSizes.readableMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.lg,
            children: [
              Icon(icon, size: AppSizes.emptyStateIcon, color: muted),
              Text(
                text,
                textAlign: TextAlign.center,
                style: context.textTheme.bodyLarge?.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const new({required this.query, required this.onOpen});

  final String query;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final results = searchResults(ref, query);
    if (results == null) return const SizedBox.shrink();
    if (results.total == 0) {
      return _Message(
        icon: Icons.search_off,
        text: l10n.searchNoResults(query),
      );
    }

    final colors = context.colors;
    final zone = tz.local;
    final today = CalendarView.dayOf(clock.now(), zone);
    final groups = [
      _Group(
        name: 'notes',
        title: l10n.searchNotes,
        icon: Icons.sticky_note_2_outlined,
        accent: colors.notes,
        tiles: [for (final n in results.notes) _noteTile(context, n)],
      ),
      _Group(
        name: 'tasks',
        title: l10n.searchTasks,
        icon: Icons.task_alt,
        accent: colors.tasks,
        tiles: [
          for (final t in results.tasks)
            ListTile(
              key: SearchPage.resultKey(t.id),
              leading: Icon(
                t.completedAt == null
                    ? Icons.radio_button_unchecked
                    : Icons.check_circle,
                color: colors.tasks,
              ),
              title: _title(t.title),
              subtitle: switch (TaskLabels.due(l10n, t, today)) {
                final due? => Text(due),
                null => null,
              },
              onTap: () => onOpen(AppRoutes.task(t.id)),
            ),
        ],
      ),
      _Group(
        name: 'events',
        title: l10n.searchEvents,
        icon: Icons.event_outlined,
        accent: colors.calendar,
        tiles: [for (final e in results.events) _eventTile(context, e, zone)],
      ),
      _Group(
        name: 'routines',
        title: l10n.searchRoutines,
        icon: Icons.check_circle_outline,
        accent: colors.routines,
        tiles: [
          for (final r in results.routines)
            ListTile(
              key: SearchPage.resultKey(r.id),
              leading: Icon(r.icon.data, color: r.color.resolve(context)),
              title: _title(r.name),
              subtitle: Text(RoutineLabels.summary(l10n, r)),
              onTap: () => onOpen(AppRoutes.routine(r.id)),
            ),
        ],
      ),
      _Group(
        name: 'people',
        title: l10n.searchPeople,
        icon: Icons.cake_outlined,
        accent: colors.birthdays,
        tiles: [for (final p in results.people) _personTile(context, p, today)],
      ),
      _Group(
        name: 'items',
        title: l10n.searchItems,
        icon: Icons.collections_bookmark_outlined,
        accent: colors.lists,
        tiles: [
          for (final i in results.items)
            _itemTile(context, i, results.listNames[i.collectionId]),
        ],
      ),
      _Group(
        name: 'tables',
        title: l10n.searchTables,
        icon: Icons.table_chart_outlined,
        accent: colors.tables,
        tiles: [
          for (final g in results.grids)
            ListTile(
              key: SearchPage.resultKey(g.id),
              leading: Icon(g.kind.icon, color: colors.tables),
              title: _title(g.name),
              subtitle: Text(l10n.gridSize(g.rows.length, g.columns.length)),
              onTap: () => onOpen(AppRoutes.table(g.id)),
            ),
        ],
      ),
      _Group(
        name: 'diagrams',
        title: l10n.searchDiagrams,
        icon: Icons.account_tree_outlined,
        accent: colors.diagrams,
        tiles: [
          for (final d in results.diagrams)
            ListTile(
              key: SearchPage.resultKey(d.id),
              leading: Icon(d.kind.icon, color: colors.diagrams),
              title: _title(d.name),
              subtitle: Text(l10n.diagramBoxCount(d.doc.nodes.length)),
              onTap: () => onOpen(AppRoutes.diagram(d.id)),
            ),
        ],
      ),
    ].where((g) => g.tiles.isNotEmpty).toList();

    return Scrollbar(
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl),
        children: [
          for (final g in groups)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.editorMaxWidth,
                ),
                child: g,
              ),
            ),
        ],
      ),
    );
  }

  static Widget _title(String text) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);

  Widget _noteTile(BuildContext context, Note note) {
    final preview = notePreview(note);
    return ListTile(
      key: SearchPage.resultKey(note.id),
      leading: Icon(
        note.isPinned ? Icons.push_pin_outlined : Icons.notes,
        color: context.colorScheme.onSurfaceVariant,
      ),
      title: _title(preview.heading ?? context.l10n.noteUntitled),
      subtitle: preview.detail == null
          ? null
          : Text(preview.detail!, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => onOpen(AppRoutes.note(note.id)),
    );
  }

  Widget _eventTile(BuildContext context, Event event, tz.Location zone) {
    final l10n = context.l10n;
    final String when;
    if (event.allDay) {
      when = EventLabels.date(l10n, event.start);
    } else {
      final local = tz.TZDateTime.from(event.start, zone);
      when = l10n.searchEventWhen(
        EventLabels.date(l10n, CalendarView.dayOf(event.start, zone)),
        EventLabels.time(l10n, local),
      );
    }
    return ListTile(
      key: SearchPage.resultKey(event.id),
      leading: Container(
        width: AppSizes.eventColorBar,
        height: AppSizes.iconLg,
        decoration: BoxDecoration(
          color: event.color.resolve(context),
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
      ),
      minLeadingWidth: AppSizes.eventColorBar,
      title: _title(event.title),
      subtitle: Text(when),
      trailing: event.rrule == null
          ? null
          : Icon(
              Icons.repeat,
              size: AppSizes.iconSm,
              color: context.colorScheme.onSurfaceVariant,
            ),
      onTap: () => onOpen(AppRoutes.event(event.id)),
    );
  }

  Widget _personTile(BuildContext context, Person person, DateTime today) {
    final next = Birthdays.next(person, today);
    return ListTile(
      key: SearchPage.resultKey(person.id),
      leading: Icon(Icons.cake_outlined, color: context.colors.birthdays),
      title: _title(person.name),
      subtitle: Text(
        PersonLabels.upcoming(
          context.l10n,
          person,
          next,
          today: Birthdays.daysBetween(today, next) == 0,
        ),
      ),
      onTap: () => onOpen(AppRoutes.person(person.id)),
    );
  }

  Widget _itemTile(BuildContext context, CollectionItem item, String? list) {
    final l10n = context.l10n;
    final subtitle = item.subtitle?.trim() ?? '';
    final text = switch ((list, subtitle.isEmpty)) {
      (null, true) => null,
      (null, false) => subtitle,
      (final l?, true) => l,
      (final l?, false) => l10n.searchItemSubtitle(l, subtitle),
    };
    return ListTile(
      key: SearchPage.resultKey(item.id),
      leading: Icon(
        Icons.bookmark_border,
        color: context.colorScheme.onSurfaceVariant,
      ),
      title: _title(item.title),
      subtitle: text == null
          ? null
          : Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
      onTap: () => onOpen(AppRoutes.item(item.collectionId, item.id)),
    );
  }
}

/// One module's results under a header with its name and count.
class _Group extends StatelessWidget {
  new({
    required String name,
    required this.title,
    required this.icon,
    required this.accent,
    required this.tiles,
  }) : super(key: SearchPage.groupKey(name));

  final String title;
  final IconData icon;
  final Color accent;
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xs,
          ),
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(icon, size: AppSizes.iconSm, color: accent),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: context.textTheme.titleSmall),
                ),
              ),
              Text(
                context.l10n.searchResultCount(tiles.length),
                style: context.textTheme.labelMedium?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        ...tiles,
      ],
    );
  }
}
