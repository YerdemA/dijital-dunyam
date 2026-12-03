import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/domain/collection_repository.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_cover.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/rating_stars.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Create / edit one list item. Leaving with a valid title saves (like the
/// note editor); "Kaydet" does the same explicitly.
class ItemFormPage extends ConsumerStatefulWidget {
  /// [itemId] `null` = new item.
  const new({required this.collectionId, required this.itemId, super.key});

  final String collectionId;
  final String? itemId;

  static const ValueKey<String> titleKey = ValueKey('itemForm.title');
  static const ValueKey<String> subtitleKey = ValueKey('itemForm.subtitle');
  static const ValueKey<String> noteKey = ValueKey('itemForm.note');
  static const ValueKey<String> saveKey = ValueKey('itemForm.save');
  static const ValueKey<String> menuKey = ValueKey('itemForm.menu');
  static const ValueKey<String> coverKey = ValueKey('itemForm.cover');
  static const ValueKey<String> removeCoverKey = ValueKey('itemForm.cover.rm');
  static ValueKey<String> statusKey(ItemStatus status) =>
      ValueKey('itemForm.status.${status.name}');

  @override
  ConsumerState<ItemFormPage> createState() => _ItemFormPageState();
}

class _ItemFormPageState extends ConsumerState<ItemFormPage> {
  late final CollectionRepository _repo;
  late final CoverStore _covers;

  Collection? _collection;
  CollectionItem? _original;
  bool _loaded = false;
  bool _missing = false;
  bool _closing = false;

  final _title = TextEditingController();
  final _subtitle = TextEditingController();
  final _note = TextEditingController();
  ItemStatus _status = ItemStatus.planned;
  int? _rating;
  String? _coverFile;
  bool _showTitleError = false;

  /// Covers picked in this form; the ones not saved are removed on close.
  final _pickedCovers = <String>{};

  @override
  void initState() {
    super.initState();
    _repo = ref.read(collectionRepositoryProvider);
    _covers = ref.read(coverStoreProvider);
    unawaited(_load());
  }

  Future<void> _load() async {
    final collection = await _repo.getCollection(widget.collectionId);
    final id = widget.itemId;
    final item = id == null ? null : await _repo.getItem(id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _collection = collection;
      _missing = collection == null || (id != null && item == null);
      _original = item;
      if (item != null) {
        _title.text = item.title;
        _subtitle.text = item.subtitle ?? '';
        _note.text = item.note ?? '';
        _status = item.status;
        _rating = item.rating;
        _coverFile = item.coverFile;
      }
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _note.dispose();
    super.dispose();
  }

  static String? _orNull(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  bool get _isDirty {
    final o = _original;
    if (o == null) {
      return _title.text.trim().isNotEmpty ||
          _subtitle.text.trim().isNotEmpty ||
          _note.text.trim().isNotEmpty ||
          _rating != null ||
          _coverFile != null ||
          _status != ItemStatus.planned;
    }
    return o.title != _title.text.trim() ||
        o.subtitle != _orNull(_subtitle.text) ||
        o.note != _orNull(_note.text) ||
        o.status != _status ||
        o.rating != _rating ||
        o.coverFile != _coverFile;
  }

  /// Saves when there is something valid to save; returns whether the form
  /// may close.
  Future<bool> _save({required bool explicit}) async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      if (explicit) {
        setState(() => _showTitleError = true);
        return false;
      }
      return true; // Leaving without a title discards the changes.
    }
    if (_isDirty) {
      final original = _original;
      if (original == null) {
        await _repo.createItem(
          collectionId: widget.collectionId,
          title: title,
          subtitle: _orNull(_subtitle.text),
          status: _status,
          rating: _rating,
          note: _orNull(_note.text),
          coverFile: _coverFile,
        );
      } else {
        await _repo.updateItem(
          original.copyWith(
            title: title,
            subtitle: _orNull(_subtitle.text),
            status: _status,
            rating: _rating,
            note: _orNull(_note.text),
            coverFile: _coverFile,
          ),
        );
        final old = original.coverFile;
        if (old != null && old != _coverFile) await _covers.delete(old);
      }
    }
    return true;
  }

  Future<void> _close({required bool explicit}) async {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final canClose = _missing || await _save(explicit: explicit);
    if (!canClose) {
      _closing = false;
      return;
    }
    // Covers picked in this form that did not end up on the item.
    final discarded = _missing || _title.text.trim().isEmpty;
    final kept = discarded ? _original?.coverFile : _coverFile;
    for (final file in _pickedCovers) {
      if (file != kept) unawaited(_covers.delete(file));
    }
    if (mounted) navigator.pop();
  }

  Future<void> _pickCover() async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      final file = await _covers.pickAndStore();
      if (file == null || !mounted) return;
      setState(() {
        _pickedCovers.add(file);
        _coverFile = file;
      });
    } on Object catch (e) {
      debugPrint('Cover pick failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l10n.itemCoverFailed)));
    }
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    await _repo.deleteItem(original.id);
    for (final file in _pickedCovers) {
      unawaited(_covers.delete(file));
    }
    final repo = _repo;
    showUndoSnackBar(
      messenger,
      message: l10n.itemDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreItem(original.id)),
    );
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final collection = _collection;
    if (!_loaded || _missing || collection == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _missing
            ? Center(child: Text(l10n.itemsNoResults))
            : const SizedBox.shrink(),
      );
    }
    final template = collection.template;
    final finishedAt = _original?.finishedAt;

    final cover = _CoverEditor(
      title: _title.text,
      coverFile: _coverFile,
      onPick: _pickCover,
      onRemove: () => setState(() => _coverFile = null),
    );

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        TextField(
          key: ItemFormPage.titleKey,
          controller: _title,
          autofocus: widget.itemId == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.itemTitleLabel,
            errorText: _showTitleError ? l10n.itemTitleRequired : null,
          ),
          onChanged: (_) => setState(() => _showTitleError = false),
        ),
        TextField(
          key: ItemFormPage.subtitleKey,
          controller: _subtitle,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: template.subtitleLabel(l10n)),
        ),
        _Section(
          label: l10n.itemStatusLabel,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final status in ItemStatus.values)
                ChoiceChip(
                  // The avatar marks the chip; a checkmark would cover it.
                  showCheckmark: false,
                  key: ItemFormPage.statusKey(status),
                  avatar: Icon(status.icon),
                  label: Text(template.statusLabel(l10n, status)),
                  selected: _status == status,
                  onSelected: (_) => setState(() => _status = status),
                ),
            ],
          ),
        ),
        if (finishedAt != null && _status == ItemStatus.done)
          Text(
            l10n.itemFinishedOn(finishedAt.toLocal()),
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        _Section(
          label: l10n.itemRatingLabel,
          child: RatingInput(
            rating: _rating,
            onChanged: (value) => setState(() => _rating = value),
          ),
        ),
        TextField(
          key: ItemFormPage.noteKey,
          controller: _note,
          minLines: 3,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.itemNoteLabel),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(explicit: false));
      },
      child: PageShortcuts(
        // A new item focuses its title field instead.
        autofocus: widget.itemId != null,
        onEscape: () => _close(explicit: false),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_original == null ? l10n.newItem : l10n.editItem),
            actions: [
              TextButton(
                key: ItemFormPage.saveKey,
                onPressed: () => _close(explicit: true),
                child: Text(l10n.save),
              ),
              if (_original != null)
                PopupMenuButton<void>(
                  key: ItemFormPage.menuKey,
                  tooltip: l10n.moreActions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      onTap: () => unawaited(_delete()),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.itemDelete),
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
                  child: LayoutBuilder(
                    builder: (context, constraints) =>
                        constraints.maxWidth >= Breakpoints.medium
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: AppSpacing.xl,
                            children: [
                              cover,
                              Expanded(child: fields),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: AppSpacing.xl,
                            children: [
                              Center(child: cover),
                              fields,
                            ],
                          ),
                  ),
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

class _CoverEditor extends StatelessWidget {
  const new({
    required this.title,
    required this.coverFile,
    required this.onPick,
    required this.onRemove,
  });

  final String title;
  final String? coverFile;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasCover = coverFile != null;
    return SizedBox(
      width: AppSizes.coverFormWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: [
          Semantics(
            button: true,
            label: hasCover ? l10n.itemCoverChange : l10n.itemCoverPick,
            child: Material(
              shape: RoundedRectangleBorder(borderRadius: context.shapes.mdAll),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ItemFormPage.coverKey,
                onTap: onPick,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    ItemCover(title: title, coverFile: coverFile),
                    Padding(
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      child: CircleAvatar(
                        backgroundColor: context.colorScheme.surface,
                        foregroundColor: context.colorScheme.onSurface,
                        child: const Icon(Icons.add_photo_alternate_outlined),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (hasCover)
            TextButton(
              key: ItemFormPage.removeCoverKey,
              onPressed: onRemove,
              child: Text(l10n.itemCoverRemove),
            ),
        ],
      ),
    );
  }
}
