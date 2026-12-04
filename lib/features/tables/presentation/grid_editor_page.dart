import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/text_input_dialog.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_cell_dialog.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_share_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum _GridMenu { share, rename, tags, addRow, addColumn, delete }

enum _LineAction { rename, type, insertBefore, insertAfter, delete }

/// Full-screen editor of a table: tap a cell to write in it, tap a header
/// for its row / column actions; zoom with the buttons, Ctrl +/− or a pinch.
class GridEditorPage extends ConsumerStatefulWidget {
  const new({required this.gridId, super.key});

  final String gridId;

  static const ValueKey<String> titleKey = ValueKey('gridEditor.title');
  static const ValueKey<String> menuKey = ValueKey('gridEditor.menu');
  static const ValueKey<String> shareKey = ValueKey('gridEditor.share');
  static const ValueKey<String> renameKey = ValueKey('gridEditor.rename');
  static const ValueKey<String> tagsKey = ValueKey('gridEditor.tags');
  static const ValueKey<String> deleteKey = ValueKey('gridEditor.delete');
  static const ValueKey<String> menuAddRowKey = ValueKey('gridEditor.addRow');
  static const ValueKey<String> menuAddColumnKey = ValueKey(
    'gridEditor.addColumn',
  );
  static const ValueKey<String> zoomInKey = ValueKey('gridEditor.zoomIn');
  static const ValueKey<String> zoomOutKey = ValueKey('gridEditor.zoomOut');
  static ValueKey<String> lineActionKey(String action) =>
      ValueKey('gridEditor.line.$action');
  static final ValueKey<String> renameLineKey = lineActionKey('rename');
  static final ValueKey<String> columnTypeKey = lineActionKey('type');
  static final ValueKey<String> insertBeforeKey = lineActionKey('before');
  static final ValueKey<String> insertAfterKey = lineActionKey('after');
  static final ValueKey<String> deleteLineKey = lineActionKey('delete');

  @override
  ConsumerState<GridEditorPage> createState() => _GridEditorPageState();
}

class _GridEditorPageState extends ConsumerState<GridEditorPage> {
  double _zoom = 1;

  // Touch pointers for the pinch zoom.
  final Map<int, Offset> _touches = {};
  double? _pinchDistance;
  double _pinchZoom = 1;

  void _setZoom(double value) => setState(
    () => _zoom = value.clamp(AppSizes.gridZoomMin, AppSizes.gridZoomMax),
  );

  void _stepZoom(int steps) => _setZoom(
    ((_zoom / AppSizes.gridZoomStep).round() + steps) * AppSizes.gridZoomStep,
  );

  double get _touchDistance {
    final [a, b] = _touches.values.take(2).toList();
    return (a - b).distance;
  }

  void _onPointerDown(PointerDownEvent e) {
    if (e.kind != PointerDeviceKind.touch) return;
    _touches[e.pointer] = e.position;
    if (_touches.length == 2) {
      setState(() {
        _pinchDistance = _touchDistance;
        _pinchZoom = _zoom;
      });
    }
  }

  void _onPointerMove(PointerMoveEvent e) {
    if (!_touches.containsKey(e.pointer)) return;
    _touches[e.pointer] = e.position;
    final start = _pinchDistance;
    if (start != null && start > 0 && _touches.length >= 2) {
      _setZoom(_pinchZoom * _touchDistance / start);
    }
  }

  void _onPointerEnd(PointerEvent e) {
    if (_touches.remove(e.pointer) == null) return;
    if (_touches.length < 2 && _pinchDistance != null) {
      setState(() => _pinchDistance = null);
    }
  }

  Future<void> _rename(Grid grid) async {
    final l10n = context.l10n;
    final name = await showTextInputDialog(
      context,
      title: l10n.tableRename,
      label: l10n.tableNameLabel,
      initial: grid.name,
    );
    if (name == null || name == grid.name) return;
    await ref.read(gridRepositoryProvider).renameGrid(grid.id, name);
  }

  Future<void> _delete(Grid grid) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(gridRepositoryProvider);
    Navigator.of(context).pop();
    await repo.deleteGrid(grid.id);
    showUndoSnackBar(
      messenger,
      message: l10n.tableDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreGrid(grid.id)),
    );
  }

  Future<void> _addLine(Grid grid, GridAxis axis, [int? index]) async {
    final l10n = context.l10n;
    final lines = grid.lines(axis);
    if (lines.length >= GridLimits.maxLines) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.gridMaxLines(GridLimits.maxLines))),
        );
      return;
    }
    final at = index ?? lines.length;
    await ref
        .read(gridRepositoryProvider)
        .addLine(
          grid.id,
          axis,
          label: GridTemplates.newLine(l10n, grid, axis, at),
          index: at,
        );
  }

  /// A tap: what it does depends on the column's type.
  Future<void> _tapCell(
    Grid grid,
    GridLine row,
    GridLine column,
    GridCell? cell,
  ) async {
    final repo = ref.read(gridRepositoryProvider);
    switch (column.type) {
      case GridCellType.checkbox:
        await repo.toggleCheck(grid.id, row.id, column.id);
      case GridCellType.date:
        final date = await pickGridDate(context, cell?.date);
        if (date == null || date == cell?.date) return;
        await repo.saveCell(
          grid.id,
          (cell ?? GridCell(rowId: row.id, columnId: column.id)).copyWith(
            date: date,
          ),
        );
      case GridCellType.tag:
        final base = cell ?? GridCell(rowId: row.id, columnId: column.id);
        final pick = await showGridTagPicker(
          context,
          tags: grid.tags,
          current: cell?.tagId,
        );
        final String? tagId;
        switch (pick) {
          case null:
            return;
          case GridTagPicked(:final id):
            tagId = id;
          case GridTagPickNew():
            final tag = await _newTag(grid);
            if (tag == null) return;
            tagId = tag.id;
        }
        if (tagId == cell?.tagId) return;
        await repo.saveCell(grid.id, base.copyWith(tagId: tagId));
      case GridCellType.text:
        await _editCell(grid, row, column, cell);
    }
  }

  Future<void> _editCell(
    Grid grid,
    GridLine row,
    GridLine column,
    GridCell? cell,
  ) async {
    final current = cell ?? GridCell(rowId: row.id, columnId: column.id);
    final result = await showGridCellDialog(
      context,
      title: context.l10n.gridCellTitle(row.label, column.label),
      cell: current,
      tags: grid.tags,
      onNewTag: () => _newTag(grid),
    );
    if (result == null || result == current) return;
    await ref.read(gridRepositoryProvider).saveCell(grid.id, result);
  }

  /// Makes a tag from the tag dialog; `null` when cancelled or full.
  Future<GridTag?> _newTag(Grid grid) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final latest = await ref.read(gridRepositoryProvider).getGrid(grid.id);
    if ((latest ?? grid).tags.length >= GridLimits.maxTags) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.gridMaxTags(GridLimits.maxTags))),
        );
      return null;
    }
    if (!mounted) return null;
    final edit = await showGridTagDialog(context);
    if (edit is! GridTagSaved) return null;
    return await ref
        .read(gridRepositoryProvider)
        .saveTag(grid.id, label: edit.label, color: edit.color);
  }

  Future<void> _editTag(Grid grid, GridTag tag, BuildContext dialog) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(gridRepositoryProvider);
    final edit = await showGridTagDialog(dialog, tag: tag);
    switch (edit) {
      case GridTagSaved(:final label, :final color):
        await repo.saveTag(grid.id, id: tag.id, label: label, color: color);
      case GridTagDeleted():
        await repo.removeTag(grid.id, tag.id);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.gridTagDeleted)));
      case null:
    }
  }

  Future<void> _manageTags(Grid grid) => showDialog<void>(
    context: context,
    builder: (dialog) => Consumer(
      builder: (dialog, ref, _) {
        final live = ref.watch(gridProvider(grid.id)).value ?? grid;
        return GridTagsDialog(
          tags: live.tags,
          onEdit: (tag) async {
            if (tag == null) {
              await _newTag(live);
            } else {
              await _editTag(live, tag, dialog);
            }
          },
        );
      },
    ),
  );

  Future<void> _lineMenu(
    Grid grid,
    GridAxis axis,
    GridLine line,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(gridRepositoryProvider);
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final isRow = axis == GridAxis.row;
    PopupMenuItem<_LineAction> item(
      _LineAction action,
      Key key,
      IconData icon,
      String label, {
      bool enabled = true,
    }) => PopupMenuItem(
      key: key,
      value: action,
      enabled: enabled,
      child: ListTile(
        enabled: enabled,
        leading: Icon(icon),
        title: Text(label),
      ),
    );
    final action = await showMenu<_LineAction>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        item(
          _LineAction.rename,
          GridEditorPage.renameLineKey,
          Icons.edit_outlined,
          isRow ? l10n.gridRenameRow : l10n.gridRenameColumn,
        ),
        if (!isRow)
          item(
            _LineAction.type,
            GridEditorPage.columnTypeKey,
            Icons.tune,
            l10n.gridColumnType,
          ),
        item(
          _LineAction.insertBefore,
          GridEditorPage.insertBeforeKey,
          isRow ? Icons.north : Icons.west,
          isRow ? l10n.gridInsertAbove : l10n.gridInsertLeft,
        ),
        item(
          _LineAction.insertAfter,
          GridEditorPage.insertAfterKey,
          isRow ? Icons.south : Icons.east,
          isRow ? l10n.gridInsertBelow : l10n.gridInsertRight,
        ),
        item(
          _LineAction.delete,
          GridEditorPage.deleteLineKey,
          Icons.delete_outline,
          isRow ? l10n.gridDeleteRow : l10n.gridDeleteColumn,
          enabled: grid.lines(axis).length > 1,
        ),
      ],
    );
    if (action == null || !mounted) return;
    final index = grid.lines(axis).indexWhere((l) => l.id == line.id);
    switch (action) {
      case _LineAction.rename:
        final label = await showTextInputDialog(
          context,
          title: isRow ? l10n.gridRenameRow : l10n.gridRenameColumn,
          label: l10n.gridLineLabel,
          initial: line.label,
          allowEmpty: true,
        );
        if (label == null || label == line.label) return;
        await repo.renameLine(grid.id, axis, line.id, label);
      case _LineAction.type:
        final type = await showGridTypeDialog(context, line.type);
        if (type == null || type == line.type) return;
        await repo.setColumnType(grid.id, line.id, type);
      case _LineAction.insertBefore:
        await _addLine(grid, axis, index);
      case _LineAction.insertAfter:
        await _addLine(grid, axis, index + 1);
      case _LineAction.delete:
        final removedAt = await repo.removeLine(grid.id, axis, line.id);
        showUndoSnackBar(
          messenger,
          message: isRow ? l10n.gridRowDeleted : l10n.gridColumnDeleted,
          undoLabel: l10n.undo,
          onUndo: () =>
              unawaited(repo.restoreLine(grid.id, axis, line, removedAt)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final grid = ref.watch(gridProvider(widget.gridId));
    final cells = ref.watch(gridCellsProvider(widget.gridId));

    switch (grid) {
      case AsyncData(value: null):
        return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text(l10n.tableNotFound)),
        );
      case AsyncData(value: final Grid g):
        return _buildEditor(g, cells.value ?? const {});
      case AsyncError(:final error):
        return Scaffold(
          appBar: AppBar(),
          body: Center(child: Text('$error')),
        );
      case _:
        return Scaffold(appBar: AppBar());
    }
  }

  Widget _buildEditor(Grid grid, Map<(String, String), GridCell> cells) {
    final l10n = context.l10n;
    final table = Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: GridTable(
        grid: grid,
        cells: cells,
        zoom: _zoom,
        scrollable: _pinchDistance == null,
        onCellTap: (row, column) =>
            _tapCell(grid, row, column, cells[(row.id, column.id)]),
        onCellLongPress: (row, column) =>
            _editCell(grid, row, column, cells[(row.id, column.id)]),
        onHeaderTap: (axis, line, position) =>
            _lineMenu(grid, axis, line, position),
        onAddRow: () => _addLine(grid, GridAxis.row),
        onAddColumn: () => _addLine(grid, GridAxis.column),
      ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
            _stepZoom(1),
        const SingleActivator(
          LogicalKeyboardKey.numpadAdd,
          control: true,
        ): () =>
            _stepZoom(1),
        const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
            _stepZoom(-1),
        const SingleActivator(
          LogicalKeyboardKey.numpadSubtract,
          control: true,
        ): () =>
            _stepZoom(-1),
        const SingleActivator(LogicalKeyboardKey.digit0, control: true): () =>
            _setZoom(1),
      },
      child: PageShortcuts(
        onEscape: () => Navigator.of(context).maybePop(),
        child: Scaffold(
          appBar: AppBar(
            title: Tooltip(
              message: l10n.tableRename,
              child: InkWell(
                key: GridEditorPage.titleKey,
                onTap: () => _rename(grid),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Text(
                    grid.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                key: GridEditorPage.zoomOutKey,
                tooltip: l10n.zoomOut,
                icon: const Icon(Icons.zoom_out),
                onPressed: _zoom > AppSizes.gridZoomMin + _epsilon
                    ? () => _stepZoom(-1)
                    : null,
              ),
              IconButton(
                key: GridEditorPage.zoomInKey,
                tooltip: l10n.zoomIn,
                icon: const Icon(Icons.zoom_in),
                onPressed: _zoom < AppSizes.gridZoomMax - _epsilon
                    ? () => _stepZoom(1)
                    : null,
              ),
              PopupMenuButton<_GridMenu>(
                key: GridEditorPage.menuKey,
                tooltip: l10n.tableMenu,
                onSelected: (choice) => switch (choice) {
                  _GridMenu.share => showGridSharePage(context, grid.id),
                  _GridMenu.rename => _rename(grid),
                  _GridMenu.tags => _manageTags(grid),
                  _GridMenu.addRow => _addLine(grid, GridAxis.row),
                  _GridMenu.addColumn => _addLine(grid, GridAxis.column),
                  _GridMenu.delete => _delete(grid),
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: GridEditorPage.shareKey,
                    value: _GridMenu.share,
                    child: ListTile(
                      leading: const Icon(Icons.image_outlined),
                      title: Text(l10n.tableShareTitle),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.renameKey,
                    value: _GridMenu.rename,
                    child: ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(l10n.tableRename),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.tagsKey,
                    value: _GridMenu.tags,
                    child: ListTile(
                      leading: const Icon(Icons.label_outline),
                      title: Text(l10n.gridTags),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.menuAddRowKey,
                    value: _GridMenu.addRow,
                    child: ListTile(
                      leading: const Icon(Icons.table_rows_outlined),
                      title: Text(l10n.gridAddRow),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.menuAddColumnKey,
                    value: _GridMenu.addColumn,
                    child: ListTile(
                      leading: const Icon(Icons.view_column_outlined),
                      title: Text(l10n.gridAddColumn),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.deleteKey,
                    value: _GridMenu.delete,
                    child: ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(l10n.tableDelete),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(top: false, child: table),
        ),
      ),
    );
  }

  static const double _epsilon = 1e-6;
}
