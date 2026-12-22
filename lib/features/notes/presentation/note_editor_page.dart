import 'dart:async';
import 'dart:convert';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/utils/image_refs.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_export.dart';
import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:dijital_dunyam/features/notes/presentation/markdown_editing.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_colors.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_session.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/markdown_toolbar.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_color_sheet.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_markdown_view.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/tag_sheets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _EditorMenu { convert, export, delete }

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
  static const ValueKey<String> exportKey = ValueKey('noteEditor.export');
  static const ValueKey<String> addItemKey = ValueKey('noteEditor.addItem');
  static const ValueKey<String> editKey = ValueKey('noteEditor.edit');
  static const ValueKey<String> readViewKey = ValueKey('noteEditor.read');

  /// Ctrl+E: switch between reading and editing.
  static const SingleActivator toggleEditKey = SingleActivator(
    LogicalKeyboardKey.keyE,
    control: true,
  );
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
  final _bodyFocus = FocusNode();
  final _undoHistory = <({String title, String body})>[];
  final _redoHistory = <({String title, String body})>[];
  ({String title, String body}) _lastContent = (title: '', body: '');

  /// Text notes open formatted (read only) until "Düzenle"; new and empty
  /// notes start in editing.
  bool _editing = true;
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
    _lastContent = (title: _title.text, body: _body.text);
    session.addListener(_onSessionChanged);
    setState(() {
      _session = session;
      _editing = widget.noteId == null || session.note.body.trim().isEmpty;
    });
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
    _bodyFocus.dispose();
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

  void _recordUndo() {
    _undoHistory.add(_lastContent);
    if (_undoHistory.length > 100) _undoHistory.removeAt(0);
    _redoHistory.clear();
  }

  void _syncLastContent() {
    _lastContent = (title: _title.text, body: _body.text);
  }

  void _restoreContent(({String title, String body}) content) {
    _title.value = TextEditingValue(
      text: content.title,
      selection: TextSelection.collapsed(offset: content.title.length),
    );
    _body.value = TextEditingValue(
      text: content.body,
      selection: TextSelection.collapsed(offset: content.body.length),
    );
    _s.update((n) => n.copyWith(title: content.title, body: content.body));
    _syncLastContent();
  }

  void _undo() {
    if (_undoHistory.isEmpty) return;
    _redoHistory.add((title: _title.text, body: _body.text));
    _restoreContent(_undoHistory.removeLast());
  }

  void _redo() {
    if (_redoHistory.isEmpty) return;
    _undoHistory.add((title: _title.text, body: _body.text));
    _restoreContent(_redoHistory.removeLast());
  }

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

  void _setEditing(bool editing) {
    setState(() => _editing = editing);
    if (editing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _bodyFocus.requestFocus();
      });
    } else {
      FocusScope.of(context).unfocus();
    }
  }

  void _toggleTask(int line) {
    _recordUndo();
    final body = NoteMarkdown.toggleTask(_s.note.body, line);
    _body.text = body;
    _s.update((n) => n.copyWith(body: body), immediate: true);
    _syncLastContent();
  }

  void _applyEdit(MarkdownEdit edit) {
    _recordUndo();
    _body.value = edit(_body.value);
    _s.update((n) => n.copyWith(body: _body.text));
    _syncLastContent();
    if (!_bodyFocus.hasFocus) _bodyFocus.requestFocus();
  }

  Future<void> _addImage() async {
    final String? name;
    try {
      name = await ref.read(coverStoreProvider).pickAndStore();
    } on Object catch (e, s) {
      debugPrint('Note image not added: $e\n$s');
      _messenger.showSnackBar(SnackBar(content: Text(_l10n.noteImageFailed)));
      return;
    }
    if (name == null || !mounted) return;
    _applyEdit((v) => MarkdownEditing.insertLine(v, ImageRefs.markdown(name!)));
  }

  Future<void> _export() async {
    final exporter = ref.read(fileExporterProvider);
    final note = _s.note;
    final text = NoteExport.markdown(note, imagePlaceholder: _l10n.noteImage);
    final title = note.title.trim();
    try {
      final result = await exporter.export(
        utf8.encode(text),
        fileName: ExportFileType.markdown.fileName(
          title.isEmpty ? _l10n.noteUntitled : title,
        ),
        type: ExportFileType.markdown,
        dialogTitle: _l10n.noteExport,
      );
      if (result == FileExportResult.saved) {
        _messenger.showSnackBar(SnackBar(content: Text(_l10n.noteExported)));
      }
    } on Object catch (e, s) {
      debugPrint('Note export failed: $e\n$s');
      _messenger.showSnackBar(SnackBar(content: Text(_l10n.noteExportFailed)));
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

    final textNote = note.kind == NoteKind.text;
    final reading = textNote && !_editing;
    return CallbackShortcuts(
      bindings: {
        if (textNote)
          NoteEditorPage.toggleEditKey: () => _setEditing(!_editing),
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
        const SingleActivator(
          LogicalKeyboardKey.keyZ,
          control: true,
          shift: true,
        ): _redo,
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redo,
      },
      child: PageShortcuts(
        // A new note focuses its text field instead.
        autofocus: widget.noteId != null,
        onEscape: () => Navigator.of(context).maybePop(),
        child: Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            actions: [
              if (note.kind == NoteKind.text && _editing) ...[
                IconButton(
                  tooltip: l10n.undo,
                  onPressed: _undoHistory.isEmpty ? null : _undo,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: l10n.noteRedo,
                  onPressed: _redoHistory.isEmpty ? null : _redo,
                  icon: const Icon(Icons.redo),
                ),
              ],
              if (note.kind == NoteKind.text)
                IconButton(
                  key: NoteEditorPage.editKey,
                  tooltip: _editing ? l10n.noteDoneEditing : l10n.noteEdit,
                  icon: Icon(_editing ? Icons.check : Icons.edit_outlined),
                  onPressed: () => _setEditing(!_editing),
                ),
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
                  _EditorMenu.export => unawaited(_export()),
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
                    key: NoteEditorPage.exportKey,
                    value: _EditorMenu.export,
                    child: ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: Text(l10n.noteExport),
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
          body: Column(
            children: [
              Expanded(
                child: Scrollbar(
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
                              readOnly: reading,
                              decoration: _plain(l10n.noteTitleHint),
                              onChanged: (v) {
                                _recordUndo();
                                session.update((n) => n.copyWith(title: v));
                                _syncLastContent();
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (reading)
                              GestureDetector(
                                key: NoteEditorPage.readViewKey,
                                behavior: HitTestBehavior.translucent,
                                onDoubleTap: () => _setEditing(true),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: AppSpacing.sm,
                                  ),
                                  child: SelectionArea(
                                    child: NoteMarkdownView(
                                      text: note.body,
                                      onToggleTask: _toggleTask,
                                      onOpenLink: (url) => unawaited(
                                        ref.read(linkOpenerProvider)(url),
                                      ),
                                      imageOf: ref
                                          .watch(coverStoreProvider)
                                          .image,
                                    ),
                                  ),
                                ),
                              )
                            else if (textNote)
                              CallbackShortcuts(
                                bindings: {
                                  const SingleActivator(
                                    LogicalKeyboardKey.keyB,
                                    control: true,
                                  ): () =>
                                      _applyEdit(MarkdownToolbar.bold),
                                  const SingleActivator(
                                    LogicalKeyboardKey.keyI,
                                    control: true,
                                  ): () =>
                                      _applyEdit(MarkdownToolbar.italic),
                                  const SingleActivator(
                                    LogicalKeyboardKey.keyK,
                                    control: true,
                                  ): () => _applyEdit(
                                    (v) => MarkdownEditing.insertLink(
                                      v,
                                      l10n.markdownLinkPlaceholder,
                                    ),
                                  ),
                                },
                                child: TextField(
                                  key: NoteEditorPage.bodyKey,
                                  controller: _body,
                                  focusNode: _bodyFocus,
                                  maxLines: null,
                                  minLines: 6,
                                  keyboardType: TextInputType.multiline,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  inputFormatters: [
                                    ListContinuationFormatter(),
                                  ],
                                  style: context.textTheme.bodyLarge,
                                  decoration: _plain(l10n.noteBodyHint),
                                  onChanged: (v) {
                                    _recordUndo();
                                    session.update((n) => n.copyWith(body: v));
                                    _syncLastContent();
                                  },
                                ),
                              )
                            else
                              _buildChecklist(note),
                            if (note.tagIds.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.lg),
                              _TagChips(
                                tagIds: note.tagIds,
                                onRemove: (id) => session.update(
                                  (n) => n.copyWith(
                                    tagIds: n.tagIds.toSet()..remove(id),
                                  ),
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
              if (textNote && _editing)
                MarkdownToolbar(
                  onEdit: _applyEdit,
                  onImage: () => unawaited(_addImage()),
                ),
            ],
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
