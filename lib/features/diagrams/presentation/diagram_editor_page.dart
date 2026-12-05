import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/sharing/document_printer.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/text_input_dialog.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_edits.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_layout.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_repository.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_presentation_page.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_painter.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_svg.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _Menu { rename, duplicate, png, svg, pdf, print, delete }

/// What a one-finger (or mouse) drag on the canvas does.
sealed class _Drag;

class _PanDrag extends _Drag {
  new(this.startPan, this.startFocal);
  final Offset startPan;
  final Offset startFocal;
}

class _PinchDrag extends _Drag {
  new(this.startScale, this.focalCanvas);
  final double startScale;
  final Offset focalCanvas;
}

class _MoveDrag extends _Drag {
  new(this.startDoc, this.startCanvas, this.ids);
  final DiagramDoc startDoc;
  final Offset startCanvas;
  final Set<String> ids;
}

class _ResizeDrag extends _Drag {
  new(this.startDoc, this.startCanvas, this.id);
  final DiagramDoc startDoc;
  final Offset startCanvas;
  final String id;
}

class _ConnectDrag extends _Drag {
  new(this.from);
  final String from;
}

/// Full-screen diagram editor: an endless canvas of boxes and arrows.
///
/// Drag a box to move it (it snaps to the grid), its corner to resize it
/// and the dot on its right to draw an arrow to another box. Drag the
/// empty canvas to move around; pinch, Ctrl + wheel or the buttons zoom.
/// Double-tap a box or arrow to edit its text, the empty canvas to add a
/// box. Shift / Ctrl + click, a long press or "Çoklu seçim" select
/// several. Changes are saved as you go; undo / redo cover the session.
class DiagramEditorPage extends ConsumerStatefulWidget {
  const new({required this.diagramId, super.key});

  final String diagramId;

  static const ValueKey<String> canvasKey = ValueKey('diagram.canvas');
  static const ValueKey<String> addKey = ValueKey('diagram.add');
  static ValueKey<String> shapeOptionKey(DiagramShape shape) =>
      ValueKey('diagram.addShape.${shape.name}');
  static const ValueKey<String> undoKey = ValueKey('diagram.undo');
  static const ValueKey<String> redoKey = ValueKey('diagram.redo');
  static const ValueKey<String> zoomInKey = ValueKey('diagram.zoomIn');
  static const ValueKey<String> zoomOutKey = ValueKey('diagram.zoomOut');
  static const ValueKey<String> fitKey = ValueKey('diagram.fit');
  static const ValueKey<String> multiKey = ValueKey('diagram.multi');
  static const ValueKey<String> menuKey = ValueKey('diagram.menu');
  static const ValueKey<String> renameKey = ValueKey('diagram.rename');
  static const ValueKey<String> duplicateKey = ValueKey('diagram.duplicate');
  static const ValueKey<String> exportKey = ValueKey('diagram.export');
  static const ValueKey<String> deleteKey = ValueKey('diagram.delete');
  static const ValueKey<String> textKey = ValueKey('diagram.text');
  static const ValueKey<String> connectKey = ValueKey('diagram.connect');
  static const ValueKey<String> colorKey = ValueKey('diagram.color');
  static ValueKey<String> colorOptionKey(DiagramColor? color) =>
      ValueKey('diagram.color.${color?.name ?? 'none'}');
  static const ValueKey<String> shapeKey = ValueKey('diagram.shape');
  static ValueKey<String> setShapeKey(DiagramShape shape) =>
      ValueKey('diagram.setShape.${shape.name}');
  static const ValueKey<String> frontKey = ValueKey('diagram.front');
  static const ValueKey<String> backKey = ValueKey('diagram.back');
  static const ValueKey<String> alignKey = ValueKey('diagram.align');
  static ValueKey<String> alignOptionKey(String name) =>
      ValueKey('diagram.align.$name');
  static const ValueKey<String> copyKey = ValueKey('diagram.copy');
  static const ValueKey<String> removeKey = ValueKey('diagram.remove');
  static const ValueKey<String> labelKey = ValueKey('diagram.label');
  static const ValueKey<String> lineKey = ValueKey('diagram.line');
  static ValueKey<String> lineOptionKey(DiagramLineStyle style) =>
      ValueKey('diagram.line.${style.name}');
  static const ValueKey<String> arrowEndKey = ValueKey('diagram.arrowEnd');
  static const ValueKey<String> arrowStartKey = ValueKey('diagram.arrowStart');
  static const ValueKey<String> childKey = ValueKey('diagram.child');
  static ValueKey<String> headOptionKey(
    DiagramHead? head, {
    required bool end,
  }) =>
      ValueKey('diagram.head.${end ? 'end' : 'start'}.${head?.name ?? 'none'}');
  static const ValueKey<String> dashedKey = ValueKey('diagram.dashed');
  static const ValueKey<String> endLabelsKey = ValueKey('diagram.endLabels');
  static const ValueKey<String> startLabelFieldKey = ValueKey(
    'diagram.startLabelField',
  );
  static const ValueKey<String> endLabelFieldKey = ValueKey(
    'diagram.endLabelField',
  );
  static const ValueKey<String> presentKey = ValueKey('diagram.present');
  static const ValueKey<String> siblingKey = ValueKey('diagram.sibling');
  static const ValueKey<String> arrangeKey = ValueKey('diagram.arrange');
  static ValueKey<String> arrangeOptionKey(DiagramLayoutStyle style) =>
      ValueKey('diagram.arrange.${style.name}');
  static const ValueKey<String> groupKey = ValueKey('diagram.group');
  static const ValueKey<String> ungroupKey = ValueKey('diagram.ungroup');
  static const ValueKey<String> imageKey = ValueKey('diagram.image');
  static const ValueKey<String> svgKey = ValueKey('diagram.svg');
  static const ValueKey<String> pdfKey = ValueKey('diagram.pdf');
  static const ValueKey<String> printKey = ValueKey('diagram.print');

  /// Debounce of saving while editing.
  static const Duration saveDelay = Duration(milliseconds: 400);

  @override
  ConsumerState<DiagramEditorPage> createState() => _DiagramEditorPageState();
}

class _DiagramEditorPageState extends ConsumerState<DiagramEditorPage> {
  DiagramHistory? _history;
  String _name = '';
  DiagramKind _kind = DiagramKind.blank;
  late final DiagramRepository _repo = ref.read(diagramRepositoryProvider);

  /// Decoded pictures by file name, and the ones being loaded.
  final Map<String, ui.Image> _images = {};
  final Set<String> _loading = {};

  Set<String> _selected = const {};
  String? _edge;
  double _scale = 1;
  Offset _pan = Offset.zero;
  Size _viewport = Size.zero;
  bool _placed = false;

  /// "Bağla": the next tapped box gets an arrow from the selected one.
  bool _connecting = false;

  /// Touch: taps add to / remove from the selection.
  bool _multi = false;

  _Drag? _drag;
  DiagramDoc? _preview;
  Offset? _connectTo;
  Offset? _doubleTapAt;

  /// Where the last pointer went down: a drag starts there, not where it
  /// was recognized (after the touch slop).
  Offset? _downAt;

  /// Pointers touching the canvas now (updated before the gesture
  /// recognizer sees the same event).
  final Set<int> _pointers = {};

  /// A second finger touched during this gesture: until every finger is
  /// up, one finger only pans. Otherwise lifting one finger of a pinch
  /// would grab the box under the other one and move it.
  bool _pinched = false;
  Timer? _saveTimer;

  /// Copied boxes (Ctrl + C) and the document they come from.
  ({DiagramDoc doc, Set<String> ids})? _clipboard;

  DiagramDoc get _doc => _preview ?? _history!.current;

  @override
  void dispose() {
    for (final image in _images.values) {
      image.dispose();
    }
    if (_saveTimer?.isActive ?? false) {
      _saveTimer!.cancel();
      final history = _history;
      if (history != null) {
        unawaited(_repo.saveDoc(widget.diagramId, history.current));
      }
    }
    super.dispose();
  }

  // ---- document ----

  void _commit(DiagramDoc doc) {
    setState(() {
      _history!.push(doc);
      _selected = {
        for (final id in _selected)
          if (doc.node(id) != null) id,
      };
      if (_edge != null && doc.edge(_edge!) == null) _edge = null;
    });
    _scheduleSave();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(DiagramEditorPage.saveDelay, () {
      final history = _history;
      if (history != null) {
        unawaited(_repo.saveDoc(widget.diagramId, history.current));
      }
    });
  }

  void _undo() {
    if (!(_history?.canUndo ?? false)) return;
    setState(_history!.undo);
    _scheduleSave();
  }

  void _redo() {
    if (!(_history?.canRedo ?? false)) return;
    setState(_history!.redo);
    _scheduleSave();
  }

  // ---- view ----

  Offset _toCanvas(Offset screen) => (screen - _pan) / _scale;

  Offset get _viewCenter =>
      _toCanvas(Offset(_viewport.width / 2, _viewport.height / 2));

  void _zoomAt(Offset screen, double scale) {
    final s = scale.clamp(DiagramLimits.minZoom, DiagramLimits.maxZoom);
    final focal = _toCanvas(screen);
    setState(() {
      _scale = s;
      _pan = screen - focal * s;
    });
  }

  void _zoomBy(double factor) => _zoomAt(
    Offset(_viewport.width / 2, _viewport.height / 2),
    _scale * factor,
  );

  /// Shows every box (at most 100 %), or the origin of an empty diagram.
  void _fit() {
    final bounds = DiagramGeometry.bounds(_doc);
    if (_viewport.isEmpty) return;
    setState(() {
      if (bounds == null) {
        _scale = 1;
        _pan = Offset(_viewport.width / 2, _viewport.height / 3);
        return;
      }
      final area = bounds.inflate(AppSizes.diagramExportMargin);
      final fit = math.min(
        _viewport.width / area.width,
        _viewport.height / area.height,
      );
      _scale = math
          .min<double>(1, fit)
          .clamp(DiagramLimits.minZoom, DiagramLimits.maxZoom);
      _pan =
          Offset(_viewport.width / 2, _viewport.height / 2) -
          area.center * _scale;
    });
  }

  // ---- selection ----

  bool get _addsToSelection =>
      _multi ||
      HardwareKeyboard.instance.isShiftPressed ||
      HardwareKeyboard.instance.isControlPressed;

  /// Adds or removes [id] (with its group).
  void _toggle(String id) => setState(() {
    _edge = null;
    final ids = _doc.withGroups({id});
    _selected = _selected.contains(id)
        ? ({..._selected}..removeAll(ids))
        : {..._selected, ...ids};
  });

  /// Selects [id] (with its group) only.
  void _selectOnly(String id) => setState(() {
    _edge = null;
    _selected = _doc.withGroups({id});
  });

  void _clearSelection() => setState(() {
    _selected = const {};
    _edge = null;
    _connecting = false;
  });

  // ---- gestures ----

  void _onTapUp(TapUpDetails d) {
    final c = _toCanvas(d.localPosition);
    final doc = _doc;
    final node = DiagramGeometry.nodeAt(doc, c);
    if (_connecting && _selected.length == 1) {
      final from = _selected.single;
      setState(() => _connecting = false);
      if (node != null && node.id != from) {
        _commit(doc.connect(newId(), from, node.id));
        _selectOnly(node.id);
      }
      return;
    }
    if (node != null) {
      _addsToSelection ? _toggle(node.id) : _selectOnly(node.id);
      return;
    }
    final edge = DiagramGeometry.edgeAt(
      doc,
      c,
      AppSizes.diagramHitSlop / _scale,
    );
    if (edge != null) {
      setState(() {
        _selected = const {};
        _edge = edge.id;
      });
      return;
    }
    _clearSelection();
  }

  void _onDoubleTap() {
    final at = _doubleTapAt;
    if (at == null) return;
    final c = _toCanvas(at);
    final node = DiagramGeometry.nodeAt(_doc, c);
    if (node != null) {
      _selectOnly(node.id);
      unawaited(_editText(node.id));
      return;
    }
    final edge = DiagramGeometry.edgeAt(
      _doc,
      c,
      AppSizes.diagramHitSlop / _scale,
    );
    if (edge != null) {
      setState(() {
        _selected = const {};
        _edge = edge.id;
      });
      unawaited(_editLabel(edge.id));
      return;
    }
    _addBox(DiagramShape.rounded, center: c);
  }

  void _onLongPress(LongPressStartDetails d) {
    final node = DiagramGeometry.nodeAt(_doc, _toCanvas(d.localPosition));
    if (node != null) _toggle(node.id);
  }

  void _onPointerDown(PointerDownEvent e) {
    _pointers.add(e.pointer);
    if (_pointers.length > 1) _pinched = true;
    _downAt = e.localPosition;
  }

  void _onPointerGone(PointerEvent e) {
    _pointers.remove(e.pointer);
    if (_pointers.isEmpty) _pinched = false;
  }

  void _onScaleStart(ScaleStartDetails d) {
    if (d.pointerCount > 1) {
      _drag = _PinchDrag(_scale, _toCanvas(d.localFocalPoint));
      return;
    }
    if (_pinched) {
      // A finger left a pinch: the remaining one pans from where it is.
      _drag = _PanDrag(_pan, d.localFocalPoint);
      return;
    }
    final start = _downAt ?? d.localFocalPoint;
    final c = _toCanvas(start);
    final doc = _doc;
    if (_selected.length == 1) {
      final n = doc.node(_selected.single);
      if (n != null) {
        if (DiagramHandles.touch(
          DiagramHandles.resize(n, _scale),
          _scale,
        ).contains(c)) {
          _drag = _ResizeDrag(doc, c, n.id);
          return;
        }
        if (DiagramHandles.touch(
          DiagramHandles.connect(n, _scale),
          _scale,
        ).contains(c)) {
          _drag = _ConnectDrag(n.id);
          return;
        }
      }
    }
    final node = DiagramGeometry.nodeAt(doc, c);
    if (node != null) {
      if (!_selected.contains(node.id)) {
        _addsToSelection ? _toggle(node.id) : _selectOnly(node.id);
      }
      final ids = doc.withGroups({..._selected, node.id});
      _drag = _MoveDrag(doc, c, {
        ...ids,
        for (final id in ids)
          if (doc.node(id) case final f? when f.shape == DiagramShape.frame)
            ...DiagramGeometry.inside(doc, f),
      });
      return;
    }
    _drag = _PanDrag(_pan, start);
  }

  void _onScaleUpdate(ScaleUpdateDetails d) {
    var drag = _drag;
    if (d.pointerCount > 1 && drag is! _PinchDrag) {
      // A second finger: zoom instead (a move in progress is dropped).
      setState(() => _preview = null);
      drag = _drag = _PinchDrag(_scale, _toCanvas(d.localFocalPoint));
    }
    final c = _toCanvas(d.localFocalPoint);
    switch (drag) {
      case _PinchDrag(:final startScale, :final focalCanvas):
        final s = (startScale * d.scale).clamp(
          DiagramLimits.minZoom,
          DiagramLimits.maxZoom,
        );
        setState(() {
          _scale = s;
          _pan = d.localFocalPoint - focalCanvas * s;
        });
      case _PanDrag(:final startPan, :final startFocal):
        setState(() => _pan = startPan + (d.localFocalPoint - startFocal));
      case _MoveDrag(:final startDoc, :final startCanvas, :final ids):
        final delta = c - startCanvas;
        setState(() => _preview = startDoc.moveNodes(ids, delta.dx, delta.dy));
      case _ResizeDrag(:final startDoc, :final startCanvas, :final id):
        final n = startDoc.node(id)!;
        final delta = c - startCanvas;
        setState(
          () => _preview = startDoc.resizeNode(
            id,
            n.width + delta.dx,
            n.height + delta.dy,
          ),
        );
      case _ConnectDrag():
        setState(() => _connectTo = c);
      case null:
        break;
    }
  }

  void _onScaleEnd(ScaleEndDetails d) {
    final drag = _drag;
    final preview = _preview;
    final to = _connectTo;
    _drag = null;
    setState(() {
      _preview = null;
      _connectTo = null;
    });
    // A second finger came down: a pinch starts, the edit is dropped.
    if (_pointers.length > 1) return;
    switch (drag) {
      case _MoveDrag(:final ids) when preview != null:
        _commit(preview.snapNodes(ids));
      case _ResizeDrag(:final id) when preview != null:
        final n = preview.node(id)!;
        _commit(
          preview.resizeNode(
            id,
            DiagramGeometry.snap(n.width),
            DiagramGeometry.snap(n.height),
          ),
        );
      case _ConnectDrag(:final from) when to != null:
        final target = DiagramGeometry.nodeAt(_doc, to);
        if (target != null && target.id != from) {
          _commit(_doc.connect(newId(), from, target.id));
        }
      default:
        break;
    }
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (HardwareKeyboard.instance.isControlPressed) {
      _zoomAt(
        event.localPosition,
        _scale * math.exp(-event.scrollDelta.dy / 400),
      );
    } else {
      setState(() => _pan -= event.scrollDelta);
    }
  }

  // ---- actions ----

  void _addBox(DiagramShape shape, {Offset? center}) {
    final l10n = context.l10n;
    if (shape == DiagramShape.image) {
      unawaited(_addImage(center: center));
      return;
    }
    if (_doc.nodes.length >= DiagramLimits.maxNodes) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.diagramMaxBoxes(DiagramLimits.maxNodes))),
        );
      return;
    }
    final (w, h) = shape.defaultSize;
    final at = center ?? _viewCenter;
    final node = DiagramNode(
      id: newId(),
      shape: shape,
      x: DiagramGeometry.snap(at.dx - w / 2),
      y: DiagramGeometry.snap(at.dy - h / 2),
      width: w,
      height: h,
    );
    _commit(_doc.addNode(node));
    _selectOnly(node.id);
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Lets the user pick a picture; `null` when cancelled, failed or at the
  /// picture limit (with a message).
  Future<String?> _pickImage() async {
    final l10n = context.l10n;
    final pictures = _doc.nodes.where((n) => n.image != null).length;
    if (pictures >= DiagramLimits.maxImages) {
      _snack(l10n.diagramMaxImages(DiagramLimits.maxImages));
      return null;
    }
    try {
      return await ref.read(coverStoreProvider).pickAndStore();
    } on Object catch (e) {
      debugPrint('Diagram picture pick failed: $e');
      if (mounted) _snack(l10n.diagramImageFailed);
      return null;
    }
  }

  Future<void> _addImage({Offset? center}) async {
    final l10n = context.l10n;
    if (_doc.nodes.length >= DiagramLimits.maxNodes) {
      _snack(l10n.diagramMaxBoxes(DiagramLimits.maxNodes));
      return;
    }
    final at = center ?? _viewCenter;
    final file = await _pickImage();
    if (file == null || !mounted) return;
    const w = DiagramLimits.nodeWidth * 1.5;
    const h = DiagramLimits.nodeWidth;
    final node = DiagramNode(
      id: newId(),
      shape: DiagramShape.image,
      x: DiagramGeometry.snap(at.dx - w / 2),
      y: DiagramGeometry.snap(at.dy - h / 2),
      width: w,
      height: h,
      image: file,
    );
    _commit(_doc.addNode(node));
    _selectOnly(node.id);
  }

  /// Another picture for the selected picture box.
  Future<void> _replaceImage(String id) async {
    final file = await _pickImage();
    if (file == null || !mounted) return;
    _commit(
      _doc.copyWith(
        nodes: [
          for (final n in _doc.nodes)
            if (n.id == id) n.copyWith(image: file) else n,
        ],
      ),
    );
  }

  /// Loads the pictures of [doc] that are not loaded yet.
  void _loadImages(DiagramDoc doc) {
    final store = ref.read(coverStoreProvider);
    for (final n in doc.nodes) {
      final name = n.image;
      if (name == null || _images.containsKey(name) || !_loading.add(name)) {
        continue;
      }
      final provider = store.image(name);
      if (provider == null) continue;
      final stream = provider.resolve(ImageConfiguration.empty);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (info, _) {
          stream.removeListener(listener);
          if (!mounted) {
            info.dispose();
            return;
          }
          setState(() => _images[name] = info.image.clone());
          info.dispose();
        },
        onError: (e, _) {
          stream.removeListener(listener);
          debugPrint('Diagram picture $name not loaded: $e');
        },
      );
      stream.addListener(listener);
    }
  }

  /// A branch from the selected box ([sibling]: from its parent), then
  /// the tree is arranged in a tree diagram, and its text is asked for.
  Future<void> _addBranch({bool sibling = false}) async {
    if (_selected.length != 1) return;
    final l10n = context.l10n;
    final doc = _doc;
    final from = sibling ? doc.parentOf(_selected.single) : _selected.single;
    if (from == null) return;
    if (doc.nodes.length >= DiagramLimits.maxNodes) {
      _snack(l10n.diagramMaxBoxes(DiagramLimits.maxNodes));
      return;
    }
    final id = newId();
    var next = doc.addChild(from, id, newId());
    if (_kind.isTree) {
      next = DiagramLayout.arrange(
        next,
        DiagramLayout.styleFor(_kind),
        around: id,
      );
    }
    _commit(next);
    _selectOnly(id);
    await _editText(id);
  }

  void _arrange(DiagramLayoutStyle style) {
    final doc = _doc;
    final around = _selected.length == 1 ? _selected.single : null;
    final next = DiagramLayout.arrange(doc, style, around: around);
    if (next == doc) {
      _snack(context.l10n.diagramArrangeNothing);
      return;
    }
    _commit(next);
  }

  /// Whether the selection is exactly one whole group.
  bool _oneGroup(DiagramDoc doc) {
    final groups = {for (final id in _selected) doc.node(id)?.group};
    return groups.length == 1 && groups.single != null;
  }

  void _group() {
    if (_selected.length < 2) return;
    _commit(_doc.group(_selected, newId()));
  }

  void _ungroup() {
    if (!_selected.any((id) => _doc.node(id)?.group != null)) return;
    _commit(_doc.ungroup(_selected));
  }

  Future<void> _editEndLabels(String id) async {
    final edge = _doc.edge(id);
    if (edge == null) return;
    final texts = await showDialog<(String, String)>(
      context: context,
      builder: (_) =>
          _EndLabelsDialog(start: edge.startLabel, end: edge.endLabel),
    );
    if (texts == null || !mounted) return;
    _commit(
      _doc.updateEdge(
        id,
        (e) => e.copyWith(startLabel: texts.$1, endLabel: texts.$2),
      ),
    );
  }

  Future<void> _present() async {
    final doc = _history!.current;
    if (DiagramGeometry.frames(doc).isEmpty) {
      _snack(context.l10n.diagramPresentNoFrames);
      return;
    }
    await DiagramPresentationPage.show(context, doc, images: Map.of(_images));
  }

  Future<void> _editText(String id) async {
    final l10n = context.l10n;
    final node = _doc.node(id);
    if (node == null) return;
    final text = await showTextInputDialog(
      context,
      title: l10n.diagramEditText,
      label: l10n.diagramText,
      initial: node.text,
      allowEmpty: true,
      maxLength: DiagramLimits.maxText,
      multiline: true,
      helper: node.shape == DiagramShape.classBox
          ? l10n.diagramClassTextHint
          : null,
    );
    if (text == null || !mounted) return;
    _commit(_doc.setText(id, text));
  }

  Future<void> _editLabel(String id) async {
    final l10n = context.l10n;
    final edge = _doc.edge(id);
    if (edge == null) return;
    final text = await showTextInputDialog(
      context,
      title: l10n.diagramEditLabel,
      label: l10n.diagramLabel,
      initial: edge.label,
      allowEmpty: true,
      maxLength: DiagramLimits.maxText,
    );
    if (text == null || !mounted) return;
    _commit(_doc.setEdgeLabel(id, text));
  }

  void _remove() {
    if (_selected.isEmpty && _edge == null) return;
    final l10n = context.l10n;
    _commit(_doc.remove(nodeIds: _selected, edgeIds: {?_edge}));
    setState(() {
      _selected = const {};
      _edge = null;
    });
    showUndoSnackBar(
      ScaffoldMessenger.of(context),
      message: l10n.diagramRemoved,
      undoLabel: l10n.undo,
      onUndo: _undo,
    );
  }

  void _duplicateSelection() {
    if (_selected.isEmpty) return;
    final (doc, ids) = _doc.duplicate(_selected, newId);
    _commit(doc);
    setState(() => _selected = ids);
  }

  void _copy() {
    if (_selected.isEmpty) return;
    _clipboard = (doc: _doc, ids: {..._selected});
  }

  void _paste() {
    final clip = _clipboard;
    if (clip == null) return;
    final (copied, ids) = clip.doc.duplicate(clip.ids, newId);
    final doc = _doc;
    final nodes = [
      for (final n in copied.nodes)
        if (ids.contains(n.id)) n,
    ];
    final room = DiagramLimits.maxNodes - doc.nodes.length;
    final kept = nodes.take(math.max(0, room)).toList();
    final keptIds = {for (final n in kept) n.id};
    final edges = [
      for (final e in copied.edges)
        if (keptIds.contains(e.from) && keptIds.contains(e.to)) e,
    ];
    if (kept.isEmpty) return;
    _commit(
      doc.copyWith(
        nodes: [...doc.nodes, ...kept],
        edges: [...doc.edges, ...edges],
      ),
    );
    setState(() => _selected = keptIds);
  }

  void _nudge(double dx, double dy) {
    if (_selected.isEmpty) return;
    _commit(_doc.moveNodes(_selected, dx, dy));
  }

  Future<void> _rename() async {
    final l10n = context.l10n;
    final name = await showTextInputDialog(
      context,
      title: l10n.diagramRename,
      label: l10n.diagramName,
      initial: _name,
      maxLength: DiagramLimits.maxName,
    );
    if (name == null || name == _name) return;
    setState(() => _name = name);
    await _repo.renameDiagram(widget.diagramId, name);
  }

  Future<void> _duplicateDiagram() async {
    final l10n = context.l10n;
    final router = GoRouter.of(context);
    await _repo.saveDoc(widget.diagramId, _history!.current);
    final copy = await _repo.duplicateDiagram(
      widget.diagramId,
      name: l10n.diagramCopyName(_name),
    );
    unawaited(router.pushReplacement(AppRoutes.diagram(copy.id)));
  }

  /// The diagram as [type] (PNG, SVG or PDF) for the exporter.
  Future<Uint8List?> _file(ExportFileType type) async {
    final doc = _history!.current;
    final palette = DiagramPalette.of(context);
    if (type == ExportFileType.svg) {
      final store = ref.read(coverStoreProvider);
      final bytes = <String, Uint8List>{};
      for (final n in doc.nodes) {
        final name = n.image;
        if (name == null || bytes.containsKey(name)) continue;
        if (await store.read(name) case final b?) bytes[name] = b;
      }
      final svg = DiagramSvg.encode(doc, palette, images: bytes);
      return svg == null ? null : utf8.encode(svg);
    }
    final frames = DiagramGeometry.frames(doc);
    if (type == ExportFileType.pdf && frames.isNotEmpty) {
      // A presentation: one page per frame.
      final pages = <Uint8List>[];
      for (final f in frames) {
        final png = await DiagramImage.png(
          doc,
          palette,
          images: _images,
          region: DiagramGeometry.rectOf(f),
        );
        if (png != null) pages.add(png);
      }
      return await ImagePdf.pages(
        pages,
        title: _name,
        pixelRatio: DiagramImage.pixelRatio,
      );
    }
    final png = await DiagramImage.png(doc, palette, images: _images);
    if (png == null || type == ExportFileType.png) return png;
    return await ImagePdf.of(
      png,
      title: _name,
      pixelRatio: DiagramImage.pixelRatio,
    );
  }

  Future<void> _export(ExportFileType type) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final exporter = ref.read(fileExporterProvider);
    try {
      final bytes = await _file(type);
      if (bytes == null) return;
      final result = await exporter.export(
        bytes,
        fileName: type.fileName(_name),
        type: type,
        dialogTitle: _name,
      );
      if (result == FileExportResult.saved) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.diagramFileSaved)));
      }
    } on Object catch (e, s) {
      debugPrint('Diagram export failed: $e\n$s');
      messenger.showSnackBar(SnackBar(content: Text(l10n.diagramFileFailed)));
    }
  }

  Future<void> _print() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final printer = ref.read(documentPrinterProvider);
    try {
      final pdf = await _file(ExportFileType.pdf);
      if (pdf == null) return;
      await printer.printPdf(pdf, name: _name);
    } on Object catch (e, s) {
      debugPrint('Diagram print failed: $e\n$s');
      messenger.showSnackBar(SnackBar(content: Text(l10n.diagramFileFailed)));
    }
  }

  Future<void> _delete() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    _saveTimer?.cancel();
    await _repo.saveDoc(widget.diagramId, _history!.current);
    await _repo.deleteDiagram(widget.diagramId);
    navigator.pop();
    showUndoSnackBar(
      messenger,
      message: l10n.diagramDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(_repo.restoreDiagram(widget.diagramId)),
    );
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    final diagram = ref.watch(diagramProvider(widget.diagramId));
    if (_history == null) {
      switch (diagram) {
        case AsyncData(value: final d?):
          _history = DiagramHistory(d.doc);
          _name = d.name;
          _kind = d.kind;
        case AsyncData():
          return Scaffold(appBar: AppBar());
        case AsyncError(:final error):
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text('$error')),
          );
        case _:
          return const Scaffold(body: SizedBox.shrink());
      }
    }
    return _buildEditor(context);
  }

  Widget _buildEditor(BuildContext context) {
    final l10n = context.l10n;
    final saves = ref.watch(fileExporterProvider).savesToFile;
    final doc = _doc;
    final history = _history!;
    final hasSelection = _selected.isNotEmpty || _edge != null;
    _loadImages(doc);

    final canvas = LayoutBuilder(
      builder: (context, constraints) {
        _viewport = constraints.biggest;
        if (!_placed) {
          _placed = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _fit();
          });
        }
        return Listener(
          onPointerSignal: _onPointerSignal,
          onPointerDown: _onPointerDown,
          onPointerUp: _onPointerGone,
          onPointerCancel: _onPointerGone,
          child: GestureDetector(
            key: DiagramEditorPage.canvasKey,
            behavior: HitTestBehavior.opaque,
            onTapUp: _onTapUp,
            onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
            onDoubleTap: _onDoubleTap,
            onLongPressStart: _onLongPress,
            onScaleStart: _onScaleStart,
            onScaleUpdate: _onScaleUpdate,
            onScaleEnd: _onScaleEnd,
            child: Semantics(
              label: l10n.diagramCanvasLabel(
                doc.nodes.length,
                doc.edges.length,
              ),
              child: ClipRect(
                child: CustomPaint(
                  size: Size.infinite,
                  painter: DiagramPainter(
                    doc: doc,
                    palette: DiagramPalette.of(context),
                    scale: _scale,
                    pan: _pan,
                    selectedNodes: _selected,
                    selectedEdge: _edge,
                    connectFrom: switch (_drag) {
                      _ConnectDrag(:final from) => from,
                      _ => null,
                    },
                    connectTo: _connectTo,
                    textScaler: MediaQuery.textScalerOf(context),
                    images: Map.of(_images),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    final shortcuts = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.delete): _remove,
      const SingleActivator(LogicalKeyboardKey.backspace): _remove,
      const SingleActivator(LogicalKeyboardKey.keyZ, control: true): _undo,
      const SingleActivator(LogicalKeyboardKey.keyY, control: true): _redo,
      const SingleActivator(
        LogicalKeyboardKey.keyZ,
        control: true,
        shift: true,
      ): _redo,
      const SingleActivator(LogicalKeyboardKey.keyD, control: true):
          _duplicateSelection,
      const SingleActivator(LogicalKeyboardKey.keyC, control: true): _copy,
      const SingleActivator(LogicalKeyboardKey.keyV, control: true): _paste,
      const SingleActivator(LogicalKeyboardKey.keyA, control: true): () =>
          setState(() {
            _edge = null;
            _selected = {for (final n in _doc.nodes) n.id};
          }),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
          _addBox(DiagramShape.rounded),
      const SingleActivator(LogicalKeyboardKey.keyG, control: true): _group,
      const SingleActivator(
        LogicalKeyboardKey.keyG,
        control: true,
        shift: true,
      ): _ungroup,
      const SingleActivator(LogicalKeyboardKey.equal, control: true): () =>
          _zoomBy(1.25),
      const SingleActivator(LogicalKeyboardKey.minus, control: true): () =>
          _zoomBy(0.8),
      const SingleActivator(LogicalKeyboardKey.digit0, control: true): _fit,
      const SingleActivator(LogicalKeyboardKey.f2): () {
        if (_selected.length == 1) unawaited(_editText(_selected.single));
        if (_edge != null) unawaited(_editLabel(_edge!));
      },
      const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
          _nudge(-DiagramLimits.grid, 0),
      const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
          _nudge(DiagramLimits.grid, 0),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
          _nudge(0, -DiagramLimits.grid),
      const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
          _nudge(0, DiagramLimits.grid),
      const SingleActivator(LogicalKeyboardKey.escape): () {
        if (hasSelection || _connecting) {
          _clearSelection();
        } else {
          Navigator.of(context).maybePop();
        }
      },
    };

    return CallbackShortcuts(
      bindings: shortcuts,
      child: Focus(
        autofocus: true,
        // Tab / Enter add a branch only while the canvas itself has focus,
        // so they still move between and press buttons.
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent ||
              !node.hasPrimaryFocus ||
              _selected.length != 1 ||
              HardwareKeyboard.instance.isShiftPressed ||
              HardwareKeyboard.instance.isControlPressed) {
            return KeyEventResult.ignored;
          }
          if (event.logicalKey == LogicalKeyboardKey.tab) {
            unawaited(_addBranch());
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.enter) {
            unawaited(_addBranch(sibling: true));
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(_name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                key: DiagramEditorPage.undoKey,
                tooltip: l10n.undo,
                icon: const Icon(Icons.undo),
                onPressed: history.canUndo ? _undo : null,
              ),
              IconButton(
                key: DiagramEditorPage.redoKey,
                tooltip: l10n.diagramRedo,
                icon: const Icon(Icons.redo),
                onPressed: history.canRedo ? _redo : null,
              ),
              PopupMenuButton<DiagramShape>(
                key: DiagramEditorPage.addKey,
                tooltip: l10n.diagramAddBox,
                icon: const Icon(Icons.add_box_outlined),
                onSelected: _addBox,
                itemBuilder: (context) => [
                  for (final s in DiagramShape.values)
                    PopupMenuItem(
                      key: DiagramEditorPage.shapeOptionKey(s),
                      value: s,
                      child: ListTile(
                        leading: Icon(s.icon),
                        title: Text(s.label(l10n)),
                      ),
                    ),
                ],
              ),
              if (doc.nodes.any((n) => n.shape == DiagramShape.frame))
                IconButton(
                  key: DiagramEditorPage.presentKey,
                  tooltip: l10n.diagramPresent,
                  icon: const Icon(Icons.slideshow_outlined),
                  onPressed: () => unawaited(_present()),
                ),
              PopupMenuButton<DiagramLayoutStyle>(
                key: DiagramEditorPage.arrangeKey,
                tooltip: l10n.diagramArrange,
                icon: const Icon(Icons.auto_awesome_mosaic_outlined),
                onSelected: _arrange,
                itemBuilder: (context) => [
                  for (final (style, icon, label) in [
                    (
                      DiagramLayoutStyle.down,
                      Icons.south,
                      l10n.diagramArrangeDown,
                    ),
                    (
                      DiagramLayoutStyle.right,
                      Icons.east,
                      l10n.diagramArrangeRight,
                    ),
                    (
                      DiagramLayoutStyle.mindMap,
                      Icons.hub_outlined,
                      l10n.diagramArrangeMindMap,
                    ),
                  ])
                    PopupMenuItem(
                      key: DiagramEditorPage.arrangeOptionKey(style),
                      value: style,
                      child: ListTile(
                        leading: Icon(icon),
                        title: Text(label),
                        trailing: DiagramLayout.styleFor(_kind) == style
                            ? const Icon(Icons.check)
                            : null,
                      ),
                    ),
                ],
              ),
              PopupMenuButton<_Menu>(
                key: DiagramEditorPage.menuKey,
                tooltip: l10n.diagramMore,
                onSelected: (m) => unawaited(switch (m) {
                  _Menu.rename => _rename(),
                  _Menu.duplicate => _duplicateDiagram(),
                  _Menu.png => _export(ExportFileType.png),
                  _Menu.svg => _export(ExportFileType.svg),
                  _Menu.pdf => _export(ExportFileType.pdf),
                  _Menu.print => _print(),
                  _Menu.delete => _delete(),
                }),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    key: DiagramEditorPage.renameKey,
                    value: _Menu.rename,
                    child: ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(l10n.diagramRename),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.exportKey,
                    value: _Menu.png,
                    enabled: !doc.isEmpty,
                    child: ListTile(
                      leading: Icon(
                        saves ? Icons.download_outlined : Icons.share_outlined,
                      ),
                      title: Text(
                        saves ? l10n.tableSaveAction : l10n.diagramExportPng,
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.svgKey,
                    value: _Menu.svg,
                    enabled: !doc.isEmpty,
                    child: ListTile(
                      leading: const Icon(Icons.polyline_outlined),
                      title: Text(
                        saves ? l10n.diagramSaveSvg : l10n.diagramExportSvg,
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.pdfKey,
                    value: _Menu.pdf,
                    enabled: !doc.isEmpty,
                    child: ListTile(
                      leading: const Icon(Icons.picture_as_pdf_outlined),
                      title: Text(
                        saves ? l10n.diagramSavePdf : l10n.diagramExportPdf,
                      ),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.printKey,
                    value: _Menu.print,
                    enabled: !doc.isEmpty,
                    child: ListTile(
                      leading: const Icon(Icons.print_outlined),
                      title: Text(l10n.diagramPrint),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.duplicateKey,
                    value: _Menu.duplicate,
                    child: ListTile(
                      leading: const Icon(Icons.copy_all_outlined),
                      title: Text(l10n.diagramDuplicate),
                    ),
                  ),
                  PopupMenuItem(
                    key: DiagramEditorPage.deleteKey,
                    value: _Menu.delete,
                    child: ListTile(
                      leading: const Icon(Icons.delete_outline),
                      title: Text(l10n.diagramDelete),
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: Stack(
            children: [
              Positioned.fill(child: canvas),
              if (doc.isEmpty)
                IgnorePointer(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Text(
                        l10n.diagramEmptyHint,
                        textAlign: TextAlign.center,
                        style: context.textTheme.bodyLarge?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              PositionedDirectional(
                end: AppSpacing.md,
                bottom: AppSpacing.md,
                child: _ViewControls(
                  scale: _scale,
                  multi: _multi,
                  onZoomIn: () => _zoomBy(1.25),
                  onZoomOut: () => _zoomBy(0.8),
                  onFit: _fit,
                  onMulti: () => setState(() => _multi = !_multi),
                ),
              ),
            ],
          ),
          bottomNavigationBar: hasSelection ? _selectionBar(context) : null,
        ),
      ),
    );
  }

  /// Head of the [end] (or start) of [edge]: none, arrow, triangle,
  /// diamonds.
  Widget _headMenu(DiagramEdge edge, {required bool end}) {
    final l10n = context.l10n;
    final on = end ? edge.arrowEnd : edge.arrowStart;
    final current = on ? (end ? edge.headEnd : edge.headStart) : null;
    return PopupMenuButton<({DiagramHead? head})>(
      key: end
          ? DiagramEditorPage.arrowEndKey
          : DiagramEditorPage.arrowStartKey,
      tooltip: end ? l10n.diagramHeadEnd : l10n.diagramHeadStart,
      icon: Icon(end ? Icons.arrow_forward : Icons.arrow_back),
      onSelected: (choice) => _commit(
        _doc.updateEdge(edge.id, (e) {
          final head = choice.head;
          return end
              ? e.copyWith(arrowEnd: head != null, headEnd: head ?? e.headEnd)
              : e.copyWith(
                  arrowStart: head != null,
                  headStart: head ?? e.headStart,
                );
        }),
      ),
      itemBuilder: (context) => [
        for (final head in <DiagramHead?>[null, ...DiagramHead.values])
          CheckedPopupMenuItem<({DiagramHead? head})>(
            key: DiagramEditorPage.headOptionKey(head, end: end),
            value: (head: head),
            checked: current == head,
            child: Text(head.label(l10n)),
          ),
      ],
    );
  }

  Widget _selectionBar(BuildContext context) {
    final l10n = context.l10n;
    final doc = _doc;
    final edge = _edge == null ? null : doc.edge(_edge!);
    final single = _selected.length == 1;

    Widget button(Key key, IconData icon, String tooltip, VoidCallback? on) =>
        IconButton(key: key, tooltip: tooltip, icon: Icon(icon), onPressed: on);

    final List<Widget> buttons;
    if (edge != null) {
      buttons = [
        button(
          DiagramEditorPage.labelKey,
          Icons.label_outline,
          l10n.diagramEditLabel,
          () => unawaited(_editLabel(edge.id)),
        ),
        PopupMenuButton<DiagramLineStyle>(
          key: DiagramEditorPage.lineKey,
          tooltip: l10n.diagramLine,
          icon: const Icon(Icons.timeline),
          onSelected: (s) =>
              _commit(doc.updateEdge(edge.id, (e) => e.copyWith(lineStyle: s))),
          itemBuilder: (context) => [
            for (final (s, label) in [
              (DiagramLineStyle.straight, l10n.diagramLineStraight),
              (DiagramLineStyle.elbow, l10n.diagramLineElbow),
            ])
              CheckedPopupMenuItem(
                key: DiagramEditorPage.lineOptionKey(s),
                value: s,
                checked: edge.lineStyle == s,
                child: Text(label),
              ),
          ],
        ),
        _headMenu(edge, end: true),
        _headMenu(edge, end: false),
        _ToggleButton(
          key: DiagramEditorPage.dashedKey,
          icon: Icons.more_horiz,
          tooltip: l10n.diagramDashed,
          selected: edge.dashed,
          onPressed: () => _commit(
            doc.updateEdge(edge.id, (e) => e.copyWith(dashed: !e.dashed)),
          ),
        ),
        button(
          DiagramEditorPage.endLabelsKey,
          Icons.onetwothree,
          l10n.diagramEndLabels,
          () => unawaited(_editEndLabels(edge.id)),
        ),
        button(
          DiagramEditorPage.removeKey,
          Icons.delete_outline,
          l10n.diagramRemove,
          _remove,
        ),
      ];
    } else {
      final aligns = [
        ('left', Icons.align_horizontal_left, l10n.diagramAlignLeft),
        ('centerX', Icons.align_horizontal_center, l10n.diagramAlignCenterX),
        ('right', Icons.align_horizontal_right, l10n.diagramAlignRight),
        ('top', Icons.align_vertical_top, l10n.diagramAlignTop),
        ('centerY', Icons.align_vertical_center, l10n.diagramAlignCenterY),
        ('bottom', Icons.align_vertical_bottom, l10n.diagramAlignBottom),
        ('spreadX', Icons.horizontal_distribute, l10n.diagramDistributeH),
        ('spreadY', Icons.vertical_distribute, l10n.diagramDistributeV),
      ];
      buttons = [
        if (single) ...[
          button(
            DiagramEditorPage.textKey,
            Icons.edit_outlined,
            l10n.diagramEditText,
            () => unawaited(_editText(_selected.single)),
          ),
          if (doc.node(_selected.single)?.shape == DiagramShape.image)
            button(
              DiagramEditorPage.imageKey,
              Icons.image_search_outlined,
              l10n.diagramImagePick,
              () => unawaited(_replaceImage(_selected.single)),
            ),
          button(
            DiagramEditorPage.childKey,
            Icons.subdirectory_arrow_right,
            l10n.diagramAddChild,
            () => unawaited(_addBranch()),
          ),
          if (doc.parentOf(_selected.single) != null)
            button(
              DiagramEditorPage.siblingKey,
              Icons.playlist_add,
              l10n.diagramAddSibling,
              () => unawaited(_addBranch(sibling: true)),
            ),
          _ToggleButton(
            key: DiagramEditorPage.connectKey,
            icon: Icons.east,
            tooltip: l10n.diagramConnect,
            selected: _connecting,
            onPressed: () {
              setState(() => _connecting = !_connecting);
              if (_connecting) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(content: Text(l10n.diagramConnectHint)),
                  );
              }
            },
          ),
        ],
        PopupMenuButton<({DiagramColor? color})>(
          key: DiagramEditorPage.colorKey,
          tooltip: l10n.diagramColor,
          icon: const Icon(Icons.palette_outlined),
          // A null menu value counts as "cancelled", so "no color" is
          // wrapped in a record.
          onSelected: (c) => _commit(doc.setColor(_selected, c.color)),
          itemBuilder: (context) => [
            for (final c in <DiagramColor?>[null, ...DiagramColor.values])
              PopupMenuItem<({DiagramColor? color})>(
                key: DiagramEditorPage.colorOptionKey(c),
                value: (color: c),
                child: ListTile(
                  leading: Icon(
                    c == null ? Icons.format_color_reset : Icons.circle,
                    color: c == null ? null : AppPalette.noteHues[c.name],
                  ),
                  title: Text(c.label(l10n)),
                ),
              ),
          ],
        ),
        PopupMenuButton<DiagramShape>(
          key: DiagramEditorPage.shapeKey,
          tooltip: l10n.diagramShape,
          icon: const Icon(Icons.category_outlined),
          onSelected: (s) => _commit(doc.setShape(_selected, s)),
          itemBuilder: (context) => [
            for (final s in DiagramShape.values)
              PopupMenuItem(
                key: DiagramEditorPage.setShapeKey(s),
                value: s,
                child: ListTile(
                  leading: Icon(s.icon),
                  title: Text(s.label(l10n)),
                ),
              ),
          ],
        ),
        if (_selected.length > 1)
          PopupMenuButton<String>(
            key: DiagramEditorPage.alignKey,
            tooltip: l10n.diagramAlign,
            icon: const Icon(Icons.align_horizontal_left),
            onSelected: (name) => _commit(switch (name) {
              'spreadX' => doc.distribute(_selected, horizontal: true),
              'spreadY' => doc.distribute(_selected, horizontal: false),
              _ => doc.align(_selected, DiagramAlign.values.byName(name)),
            }),
            itemBuilder: (context) => [
              for (final (name, icon, label) in aligns)
                PopupMenuItem(
                  key: DiagramEditorPage.alignOptionKey(name),
                  value: name,
                  enabled: !name.startsWith('spread') || _selected.length > 2,
                  child: ListTile(leading: Icon(icon), title: Text(label)),
                ),
            ],
          ),
        if (_selected.length > 1 && !_oneGroup(doc))
          button(
            DiagramEditorPage.groupKey,
            Icons.workspaces_outline,
            l10n.diagramGroup,
            _group,
          ),
        if (_selected.any((id) => doc.node(id)?.group != null))
          button(
            DiagramEditorPage.ungroupKey,
            Icons.workspaces_filled,
            l10n.diagramUngroup,
            _ungroup,
          ),
        button(
          DiagramEditorPage.frontKey,
          Icons.flip_to_front,
          l10n.diagramFront,
          () => _commit(doc.reorder(_selected, front: true)),
        ),
        button(
          DiagramEditorPage.backKey,
          Icons.flip_to_back,
          l10n.diagramBack,
          () => _commit(doc.reorder(_selected, front: false)),
        ),
        button(
          DiagramEditorPage.copyKey,
          Icons.content_copy_outlined,
          l10n.diagramCopyBoxes,
          _duplicateSelection,
        ),
        button(
          DiagramEditorPage.removeKey,
          Icons.delete_outline,
          l10n.diagramRemove,
          _remove,
        ),
      ];
    }

    return Material(
      color: context.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              if (_selected.length > 1)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.sm,
                    end: AppSpacing.xs,
                  ),
                  child: Text(
                    l10n.diagramSelected(_selected.length),
                    style: context.textTheme.labelLarge,
                  ),
                ),
              ...buttons,
            ],
          ),
        ),
      ),
    );
  }
}

/// An icon button that shows an on / off state.
class _ToggleButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.selected,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    isSelected: selected,
    icon: Icon(icon),
    selectedIcon: Icon(icon, color: context.colors.diagrams),
    style: selected
        ? IconButton.styleFrom(
            backgroundColor: context.colors.diagrams.withValues(
              alpha: AppOpacity.tint,
            ),
          )
        : null,
    onPressed: onPressed,
  );
}

/// Zoom buttons, the zoom level and the multi-select switch.
class _ViewControls extends StatelessWidget {
  const new({
    required this.scale,
    required this.multi,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onFit,
    required this.onMulti,
  });

  final double scale;
  final bool multi;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onFit;
  final VoidCallback onMulti;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      margin: EdgeInsets.zero,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ToggleButton(
            key: DiagramEditorPage.multiKey,
            icon: Icons.select_all,
            tooltip: l10n.diagramSelectMany,
            selected: multi,
            onPressed: onMulti,
          ),
          IconButton(
            key: DiagramEditorPage.zoomOutKey,
            tooltip: l10n.zoomOut,
            icon: const Icon(Icons.zoom_out),
            onPressed: scale > DiagramLimits.minZoom ? onZoomOut : null,
          ),
          Text(
            l10n.gridPercent((scale * 100).round()),
            style: context.textTheme.labelMedium,
          ),
          IconButton(
            key: DiagramEditorPage.zoomInKey,
            tooltip: l10n.zoomIn,
            icon: const Icon(Icons.zoom_in),
            onPressed: scale < DiagramLimits.maxZoom ? onZoomIn : null,
          ),
          IconButton(
            key: DiagramEditorPage.fitKey,
            tooltip: l10n.diagramFit,
            icon: const Icon(Icons.fit_screen_outlined),
            onPressed: onFit,
          ),
        ],
      ),
    );
  }
}

/// Asks for the texts at both ends of a connection.
class _EndLabelsDialog extends StatefulWidget {
  const new({required this.start, required this.end});

  final String start;
  final String end;

  @override
  State<_EndLabelsDialog> createState() => _EndLabelsDialogState();
}

class _EndLabelsDialogState extends State<_EndLabelsDialog> {
  late final _start = TextEditingController(text: widget.start);
  late final _end = TextEditingController(text: widget.end);

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  void _save() =>
      Navigator.of(context).pop((_start.text.trim(), _end.text.trim()));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.diagramEndLabels),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: DiagramEditorPage.startLabelFieldKey,
            controller: _start,
            autofocus: true,
            maxLength: DiagramLimits.maxName,
            decoration: InputDecoration(labelText: l10n.diagramStartLabel),
          ),
          TextField(
            key: DiagramEditorPage.endLabelFieldKey,
            controller: _end,
            maxLength: DiagramLimits.maxName,
            decoration: InputDecoration(labelText: l10n.diagramEndLabel),
            onSubmitted: (_) => _save(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
