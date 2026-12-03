import 'dart:async';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_colors.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_session.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_color_sheet.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/tag_sheets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _EditorMenu { convert, delete }

/// Full-screen note editor. Saves automatically; there is no save button.
class NoteEditorPage extends ConsumerStatefulWidget {
  /// [noteId] `null` = new note.
  const new({required this.noteId, super.key});

  final String? noteId;

  static const ValueKey<String> titleKey = ValueKey('noteEditor.title');
  static const ValueKey<String> bodyKey = ValueKey('noteEditor.body');
  static const ValueKey<String> pinKey = ValueKey('noteEditor.pin');
  static const ValueKey<String> colorKey = ValueKey('noteEditor.color');
  static const ValueKey<String> tagsKey = ValueKey('noteEditor.tags');
  static const ValueKey<String> menuKey = ValueKey('noteEditor.menu');
  static const ValueKey<String> addItemKey = ValueKey('noteEditor.addItem');
  static ValueKey<String> itemKey(int index) =>
      ValueKey('noteEditor.item.$index');
  static ValueKey<String> itemCheckKey(int index) =>
      ValueKey('noteEditor.itemCheck.$index');

  @override
  ConsumerState<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends ConsumerState<NoteEditorPage> {
  late final NoteRepository _repo;
  NoteEditorSession? _session;
  bool _missing = false;
  bool _deleted = false;

  final _title = TextEditingController();
  final _body = TextEditingController();
  final _items = <String, TextEditingController>{};
  final _itemFocus = <String, FocusNode>{};
  String? _focusItemId;

  // Captured for use after the page is gone (close result snackbar).
  late ScaffoldMessengerState _messenger;
  late AppLocalizations _l10n;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(noteRepositoryProvider);
    final id = widget.noteId;
    if (id == null) {
      _start(NoteEditorSession.create(_repo));
    } else {
      unawaited(_load(id));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
    _l10n = context.l10n;
  }

  Future<void> _load(String id) async {
    final note = await _repo.getNote(id);
    if (!mounted) return;
    if (note == null) {
      setState(() => _missing = true);
    } else {
      _start(NoteEditorSession.existing(_repo, note));
    }
  }

  void _start(NoteEditorSession session) {
    _title.text = session.note.title;
    _body.text = session.note.body;
    session.addListener(_onSessionChanged);
    setState(() => _session = session);
  }

  void _onSessionChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    final session = _session;
    if (session != null) {
      session.removeListener(_onSessionChanged);
      if (!_deleted) {
        final messenger = _messenger;
        final l10n = _l10n;
        final repo = _repo;
        unawaited(
          session
              .close()
              .then((result) {
                if (result is NoteEmptiedAndDeleted) {
                  showUndoSnackBar(
                    messenger,
                    message: l10n.noteEmptyDeleted,
                    undoLabel: l10n.undo,
                    onUndo: () => unawaited(repo.restoreNote(result.noteId)),
                  );
                }
              })
              .whenComplete(session.dispose),
        );
      } else {
        session.dispose();
      }
    }
    _title.dispose();
    _body.dispose();
    for (final c in _items.values) {
      c.dispose();
    }
    for (final f in _itemFocus.values) {
      f.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------- actions

  NoteEditorSession get _s => _session!;

  void _togglePin() =>
      _s.update((n) => n.copyWith(isPinned: !n.isPinned), immediate: true);

  Future<void> _pickColor() async {
    final choice = await showNoteColorSheet(context, current: _s.note.color);
    if (choice == null || !mounted) return;
    _s.update((n) => n.copyWith(color: choice.color), immediate: true);
  }

  Future<void> _pickTags() => showTagPickerSheet(
    context,
    selected: _s.note.tagIds,
    onChanged: (ids) =>
        _s.update((n) => n.copyWith(tagIds: ids), immediate: true),
  );

  void _convert() {
    final note = _s.note;
    if (note.kind == NoteKind.text) {
      _s.update((n) => n.toChecklist(newId), immediate: true);
      // Start typing right away.
      if (_s.note.checklist.isEmpty) _insertItemAfter(-1);
    } else {
      _s.update((n) => n.toText(), immediate: true);
      _body.text = _s.note.body;
    }
  }

  Future<void> _delete() async {
    final navigator = Navigator.of(context);
    _deleted = true;
    final id = await _s.delete();
    if (id != null) {
      final repo = _repo;
      showUndoSnackBar(
        _messenger,
        message: _l10n.noteDeleted,
        undoLabel: _l10n.undo,
        onUndo: () => unawaited(repo.restoreNote(id)),
      );
    }
    if (mounted) navigator.pop();
  }

  // ----------------------------------------------------------- checklist

  TextEditingController _itemController(ChecklistItem item) =>
      _items.putIfAbsent(item.id, () => TextEditingController(text: item.text));

  FocusNode _itemFocusNode(String id) =>
      _itemFocus.putIfAbsent(id, FocusNode.new);

  void _updateItems(
    List<ChecklistItem> Function(List<ChecklistItem>) change, {
    bool immediate = false,
  }) => _s.update(
    (n) => n.copyWith(checklist: change(n.checklist)),
    immediate: immediate,
  );

  void _insertItemAfter(int index) {
    final item = ChecklistItem(id: newId());
    _focusItemId = item.id;
    _updateItems((list) => [...list]..insert(index + 1, item));
  }

  void _removeItem(String id) {
    _updateItems(
      (list) => [...list]..removeWhere((i) => i.id == id),
      immediate: true,
    );
    _items.remove(id)?.dispose();
    _itemFocus.remove(id)?.dispose();
  }

  void _requestPendingFocus() {
    final id = _focusItemId;
    if (id == null) return;
    _focusItemId = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _itemFocus[id]?.requestFocus();
    });
  }

  // --------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final session = _session;
    if (session == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _missing
            ? Center(child: Text(l10n.notesNoResults))
            : const SizedBox.shrink(),
      );
    }
    final note = session.note;
    final background = note.color.background(context);
    _requestPendingFocus();

    return PageShortcuts(
      // A new note focuses its text field instead.
      autofocus: widget.noteId != null,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          actions: [
            IconButton(
              key: NoteEditorPage.pinKey,
              tooltip: note.isPinned ? l10n.noteUnpin : l10n.notePin,
              isSelected: note.isPinned,
              icon: const Icon(Icons.push_pin_outlined),
              selectedIcon: const Icon(Icons.push_pin),
              onPressed: _togglePin,
            ),
            IconButton(
              key: NoteEditorPage.colorKey,
              tooltip: l10n.noteColor,
              icon: const Icon(Icons.palette_outlined),
              onPressed: _pickColor,
            ),
            IconButton(
              key: NoteEditorPage.tagsKey,
              tooltip: l10n.noteTags,
              icon: const Icon(Icons.label_outline),
              onPressed: _pickTags,
            ),
            PopupMenuButton<_EditorMenu>(
              key: NoteEditorPage.menuKey,
              tooltip: l10n.moreActions,
              onSelected: (value) => switch (value) {
                _EditorMenu.convert => _convert(),
                _EditorMenu.delete => unawaited(_delete()),
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _EditorMenu.convert,
                  child: ListTile(
                    leading: Icon(
                      note.kind == NoteKind.text
                          ? Icons.checklist
                          : Icons.notes,
                    ),
                    title: Text(
                      note.kind == NoteKind.text
                          ? l10n.noteToChecklist
                          : l10n.noteToText,
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _EditorMenu.delete,
                  child: ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: Text(l10n.noteDelete),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Scrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxl,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.editorMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      key: NoteEditorPage.titleKey,
                      controller: _title,
                      autofocus: widget.noteId == null,
                      maxLines: null,
                      textCapitalization: TextCapitalization.sentences,
                      style: context.textTheme.titleLarge,
                      decoration: _plain(l10n.noteTitleHint),
                      onChanged: (v) =>
                          session.update((n) => n.copyWith(title: v)),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (note.kind == NoteKind.text)
                      TextField(
                        key: NoteEditorPage.bodyKey,
                        controller: _body,
                        maxLines: null,
                        minLines: 6,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: context.textTheme.bodyLarge,
                        decoration: _plain(l10n.noteBodyHint),
                        onChanged: (v) =>
                            session.update((n) => n.copyWith(body: v)),
                      )
                    else
                      _buildChecklist(note),
                    if (note.tagIds.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      _TagChips(
                        tagIds: note.tagIds,
                        onRemove: (id) => session.update(
                          (n) =>
                              n.copyWith(tagIds: n.tagIds.toSet()..remove(id)),
                          immediate: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _plain(String hint) => InputDecoration(
    hintText: hint,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    filled: false,
    contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
  );

  Widget _buildChecklist(Note note) {
    final l10n = context.l10n;
    final muted = context.colorScheme.onSurfaceVariant;
    final items = note.checklist;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, item) in items.indexed)
          Row(
            key: ValueKey(item.id),
            children: [
              Checkbox(
                key: NoteEditorPage.itemCheckKey(index),
                value: item.done,
                onChanged: (done) => _updateItems(
                  (list) => [
                    for (final i in list)
                      if (i.id == item.id)
                        i.copyWith(done: done ?? false)
                      else
                        i,
                  ],
                  immediate: true,
                ),
              ),
              Expanded(
                child: TextField(
                  key: NoteEditorPage.itemKey(index),
                  controller: _itemController(item),
                  focusNode: _itemFocusNode(item.id),
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  style: context.textTheme.bodyLarge?.copyWith(
                    color: item.done ? muted : null,
                    decoration: item.done ? TextDecoration.lineThrough : null,
                  ),
                  decoration: _plain(l10n.noteChecklistItemHint),
                  onChanged: (v) => _updateItems(
                    (list) => [
                      for (final i in list)
                        if (i.id == item.id) i.copyWith(text: v) else i,
                    ],
                  ),
                  onSubmitted: (_) => _insertItemAfter(index),
                ),
              ),
              IconButton(
                tooltip: l10n.noteChecklistRemove,
                icon: const Icon(Icons.close),
                onPressed: () => _removeItem(item.id),
              ),
            ],
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            key: NoteEditorPage.addItemKey,
            onPressed: () => _insertItemAfter(items.length - 1),
            icon: const Icon(Icons.add),
            label: Text(l10n.noteChecklistAdd),
          ),
        ),
      ],
    );
  }
}

class _TagChips extends ConsumerWidget {
  const new({required this.tagIds, required this.onRemove});

  final Set<String> tagIds;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tags = ref.watch(noteTagsProvider).value ?? const <Tag>[];
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final tag in tags)
          if (tagIds.contains(tag.id))
            InputChip(label: Text(tag.name), onDeleted: () => onRemove(tag.id)),
      ],
    );
  }
}
