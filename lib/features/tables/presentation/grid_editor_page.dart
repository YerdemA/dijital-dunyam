import 'dart:async';

import 'package:clock/clock.dart';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/text_input_dialog.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_layout.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_cell_dialog.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_share_page.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_style_dialogs.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _GridMenu {
  share,
  rename,
  look,
  today,
  tags,
  hidden,
  addRow,
  addColumn,
  newWeek,
  duplicate,
  saveTemplate,
  delete,
}

enum _LineAction {
  rename,
  type,
  look,
  resetSize,
  moveBefore,
  moveAfter,
  insertBefore,
  insertAfter,
  duplicate,
  hide,
  delete,
}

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
  static const ValueKey<String> tableLookKey = ValueKey('gridEditor.look');
  static const ValueKey<String> hiddenKey = ValueKey('gridEditor.hidden');
  static const ValueKey<String> duplicateKey = ValueKey('gridEditor.duplicate');
  static const ValueKey<String> newWeekKey = ValueKey('gridEditor.newWeek');
  static const ValueKey<String> showOnTodayKey = ValueKey('gridEditor.today');
  static const ValueKey<String> saveTemplateKey = ValueKey(
    'gridEditor.saveTemplate',
  );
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
  static final ValueKey<String> lineLookKey = lineActionKey('look');
  static final ValueKey<String> resetSizeKey = lineActionKey('resetSize');
  static final ValueKey<String> moveBeforeKey = lineActionKey('moveBefore');
  static final ValueKey<String> moveAfterKey = lineActionKey('moveAfter');
  static final ValueKey<String> duplicateLineKey = lineActionKey('duplicate');
  static final ValueKey<String> hideKey = lineActionKey('hide');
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
      mergeLabel: _mergeLabel(grid, row, column),
      onMerge: () => _merge(grid.id, row, column),
    );
    if (result == null || result == current) return;
    await ref.read(gridRepositoryProvider).saveCell(grid.id, result);
  }

  String _mergeLabel(Grid grid, GridLine row, GridLine column) {
    final layout = GridLayout.of(grid);
    final r = layout.rows.indexWhere((l) => l.id == row.id);
    final c = layout.columns.indexWhere((l) => l.id == column.id);
    final block = layout.blockAt(r, c);
    return context.l10n.gridMergeSize(
      block?.rowSpan ?? 1,
      block?.columnSpan ?? 1,
    );
  }

  /// Merge dialog for the cell; returns the new size label when changed.
  Future<String?> _merge(String gridId, GridLine row, GridLine column) async {
    final repo = ref.read(gridRepositoryProvider);
    final grid = await repo.getGrid(gridId);
    if (grid == null || !mounted) return null;
    final layout = GridLayout.of(grid);
    final r = layout.rows.indexWhere((l) => l.id == row.id);
    final c = layout.columns.indexWhere((l) => l.id == column.id);
    if (r < 0 || c < 0) return null;
    final block = layout.blockAt(r, c);
    // Checked against the other merges (this cell's own may change).
    final others = GridLayout.of(
      grid.copyWith(
        style: grid.style.copyWith(
          merges: [
            for (final m in grid.style.merges)
              if (m.rowId != row.id || m.columnId != column.id) m,
          ],
        ),
      ),
    );
    final spans = await showGridMergeDialog(
      context,
      rowSpan: block?.rowSpan ?? 1,
      columnSpan: block?.columnSpan ?? 1,
      maxRows: layout.rows.length - r,
      maxColumns: layout.columns.length - c,
      canMerge: (rows, columns) => others.canMerge(r, c, rows, columns),
    );
    if (spans == null) return null;
    await repo.setMerge(
      gridId,
      row.id,
      column.id,
      rowSpan: spans.rows,
      columnSpan: spans.columns,
    );
    if (!mounted) return null;
    return context.l10n.gridMergeSize(spans.rows, spans.columns);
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

  Future<void> _tableLook(Grid grid) async {
    final result = await showGridThemeDialog(context, grid.style);
    if (result == null) return;
    await ref
        .read(gridRepositoryProvider)
        .setTheme(
          grid.id,
          theme: result.theme,
          headerColor: result.headerColor,
        );
  }

  Future<void> _hiddenColumns(Grid grid) => showDialog<void>(
    context: context,
    builder: (dialog) => Consumer(
      builder: (dialog, ref, _) {
        final live = ref.watch(gridProvider(grid.id)).value ?? grid;
        final hidden = live.hiddenColumns;
        if (hidden.isEmpty) {
          // All shown again: nothing left to list.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (dialog.mounted) Navigator.of(dialog).maybePop();
          });
        }
        return GridHiddenColumnsDialog(
          columns: hidden,
          onShow: (c) => unawaited(
            ref
                .read(gridRepositoryProvider)
                .updateLine(
                  live.id,
                  GridAxis.column,
                  c.copyWith(hidden: false),
                ),
          ),
        );
      },
    ),
  );

  /// A copy of the table; [newWeek] keeps the name and unticks the boxes.
  Future<void> _duplicate(Grid grid, {bool newWeek = false}) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final copy = await ref
        .read(gridRepositoryProvider)
        .duplicateGrid(
          grid.id,
          name: newWeek ? grid.name : l10n.gridCopyLabel(grid.name),
          clearChecks: newWeek,
        );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            newWeek ? l10n.gridNewWeekDone : l10n.gridTableDuplicated,
          ),
        ),
      );
    // Opens the copy in place of the original.
    unawaited(router.pushReplacement(AppRoutes.table(copy.id)));
  }

  Future<void> _saveTemplate(Grid grid) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    await ref
        .read(gridRepositoryProvider)
        .duplicateGrid(grid.id, name: grid.name, asTemplate: true);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.gridTemplateSaved)));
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
    final shown = isRow ? grid.rows : grid.shownColumns;
    final shownIndex = shown.indexWhere((l) => l.id == line.id);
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
          _LineAction.look,
          GridEditorPage.lineLookKey,
          Icons.palette_outlined,
          l10n.gridLineLook,
        ),
        if (line.size != 1)
          item(
            _LineAction.resetSize,
            GridEditorPage.resetSizeKey,
            Icons.fit_screen_outlined,
            l10n.gridResetSize,
          ),
        item(
          _LineAction.moveBefore,
          GridEditorPage.moveBeforeKey,
          isRow ? Icons.arrow_upward : Icons.arrow_back,
          isRow ? l10n.gridMoveUp : l10n.gridMoveLeft,
          enabled: shownIndex > 0,
        ),
        item(
          _LineAction.moveAfter,
          GridEditorPage.moveAfterKey,
          isRow ? Icons.arrow_downward : Icons.arrow_forward,
          isRow ? l10n.gridMoveDown : l10n.gridMoveRight,
          enabled: shownIndex < shown.length - 1,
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
          _LineAction.duplicate,
          GridEditorPage.duplicateLineKey,
          Icons.content_copy_outlined,
          isRow ? l10n.gridDuplicateRow : l10n.gridDuplicateColumn,
        ),
        if (!isRow)
          item(
            _LineAction.hide,
            GridEditorPage.hideKey,
            Icons.visibility_off_outlined,
            l10n.gridHideColumn,
            enabled: shown.length > 1,
          ),
        item(
          _LineAction.delete,
          GridEditorPage.deleteLineKey,
          Icons.delete_outline,
          isRow ? l10n.gridDeleteRow : l10n.gridDeleteColumn,
          enabled: shown.length > 1,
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
      case _LineAction.look:
        final changed = await showGridLineLookDialog(context, axis, line);
        if (changed == null || changed == line) return;
        await repo.updateLine(grid.id, axis, changed);
      case _LineAction.resetSize:
        await repo.updateLine(grid.id, axis, line.copyWith(size: 1));
      case _LineAction.moveBefore || _LineAction.moveAfter:
        // Next to the neighbor that is shown (hidden columns stay put).
        final step = action == _LineAction.moveBefore ? -1 : 1;
        final neighbor = shown[shownIndex + step];
        await repo.moveLine(
          grid.id,
          axis,
          line.id,
          grid.lines(axis).indexWhere((l) => l.id == neighbor.id),
        );
      case _LineAction.duplicate:
        if (grid.lines(axis).length >= GridLimits.maxLines) {
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(content: Text(l10n.gridMaxLines(GridLimits.maxLines))),
            );
          return;
        }
        await repo.duplicateLine(
          grid.id,
          axis,
          line.id,
          label: l10n.gridCopyLabel(line.label),
        );
      case _LineAction.hide:
        await repo.updateLine(grid.id, axis, line.copyWith(hidden: true));
        showUndoSnackBar(
          messenger,
          message: l10n.gridColumnHidden,
          undoLabel: l10n.undo,
          onUndo: () => unawaited(
            repo.updateLine(grid.id, axis, line.copyWith(hidden: false)),
          ),
        );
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
    final todayLine = GridTemplates.todayLine(l10n, grid, clock.now());
    // "Yeni hafta" only makes sense with tick boxes.
    final hasChecks =
        grid.columns.any((c) => c.type == GridCellType.checkbox) ||
        cells.values.any((c) => c.checked != null);
    final table = Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: GridTable(
        grid: grid,
        cells: cells,
        zoom: _zoom,
        today: todayLine == null
            ? null
            : (axis: todayLine.axis, lineId: todayLine.line.id),
        scrollable: _pinchDistance == null,
        onCellTap: (row, column) =>
            _tapCell(grid, row, column, cells[(row.id, column.id)]),
        onCellLongPress: (row, column) =>
            _editCell(grid, row, column, cells[(row.id, column.id)]),
        onHeaderTap: (axis, line, position) =>
            _lineMenu(grid, axis, line, position),
        onAddRow: () => _addLine(grid, GridAxis.row),
        onAddColumn: () => _addLine(grid, GridAxis.column),
        onResize: (axis, line, size) => unawaited(
          ref
              .read(gridRepositoryProvider)
              .updateLine(grid.id, axis, line.copyWith(size: size)),
        ),
        onMove: (axis, lineId, index) => unawaited(
          ref
              .read(gridRepositoryProvider)
              .moveLine(grid.id, axis, lineId, index),
        ),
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
                  _GridMenu.look => _tableLook(grid),
                  _GridMenu.today =>
                    ref
                        .read(gridRepositoryProvider)
                        .setShowOnToday(grid.id, show: !grid.style.showOnToday),
                  _GridMenu.tags => _manageTags(grid),
                  _GridMenu.hidden => _hiddenColumns(grid),
                  _GridMenu.duplicate => _duplicate(grid),
                  _GridMenu.newWeek => _duplicate(grid, newWeek: true),
                  _GridMenu.saveTemplate => _saveTemplate(grid),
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
                    key: GridEditorPage.tableLookKey,
                    value: _GridMenu.look,
                    child: ListTile(
                      leading: const Icon(Icons.palette_outlined),
                      title: Text(l10n.gridTableLook),
                    ),
                  ),
                  if (todayLine != null)
                    CheckedPopupMenuItem(
                      key: GridEditorPage.showOnTodayKey,
                      value: _GridMenu.today,
                      checked: grid.style.showOnToday,
                      child: Text(l10n.gridShowOnToday),
                    ),
                  if (grid.hiddenColumns.isNotEmpty)
                    PopupMenuItem(
                      key: GridEditorPage.hiddenKey,
                      value: _GridMenu.hidden,
                      child: ListTile(
                        leading: const Icon(Icons.visibility_outlined),
                        title: Text(
                          l10n.gridHiddenColumns(grid.hiddenColumns.length),
                        ),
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
                  if (hasChecks)
                    PopupMenuItem(
                      key: GridEditorPage.newWeekKey,
                      value: _GridMenu.newWeek,
                      child: ListTile(
                        leading: const Icon(Icons.restart_alt),
                        title: Text(l10n.gridNewWeek),
                      ),
                    ),
                  PopupMenuItem(
                    key: GridEditorPage.duplicateKey,
                    value: _GridMenu.duplicate,
                    child: ListTile(
                      leading: const Icon(Icons.copy_all_outlined),
                      title: Text(l10n.gridDuplicateTable),
                    ),
                  ),
                  PopupMenuItem(
                    key: GridEditorPage.saveTemplateKey,
                    value: _GridMenu.saveTemplate,
                    child: ListTile(
                      leading: const Icon(Icons.bookmark_add_outlined),
                      title: Text(l10n.gridSaveTemplate),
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
