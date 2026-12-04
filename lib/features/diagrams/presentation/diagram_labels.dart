import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:material_ui/material_ui.dart';

extension DiagramKindLabels on DiagramKind {
  IconData get icon => switch (this) {
    DiagramKind.blank => Icons.draw_outlined,
    DiagramKind.steps => Icons.linear_scale,
    DiagramKind.flow => Icons.account_tree_outlined,
    DiagramKind.board => Icons.sticky_note_2_outlined,
  };

  /// Template name, also the default name of a new diagram.
  String label(AppLocalizations l10n) => switch (this) {
    DiagramKind.blank => l10n.diagramKindBlank,
    DiagramKind.steps => l10n.diagramKindSteps,
    DiagramKind.flow => l10n.diagramKindFlow,
    DiagramKind.board => l10n.diagramKindBoard,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    DiagramKind.blank => l10n.diagramKindBlankHint,
    DiagramKind.steps => l10n.diagramKindStepsHint,
    DiagramKind.flow => l10n.diagramKindFlowHint,
    DiagramKind.board => l10n.diagramKindBoardHint,
  };
}

extension DiagramShapeLabels on DiagramShape {
  IconData get icon => switch (this) {
    DiagramShape.rectangle => Icons.crop_square,
    DiagramShape.rounded => Icons.rounded_corner,
    DiagramShape.ellipse => Icons.circle_outlined,
    DiagramShape.diamond => Icons.change_history,
    DiagramShape.note => Icons.sticky_note_2_outlined,
    DiagramShape.text => Icons.title,
  };

  String label(AppLocalizations l10n) => switch (this) {
    DiagramShape.rectangle => l10n.diagramShapeRectangle,
    DiagramShape.rounded => l10n.diagramShapeRounded,
    DiagramShape.ellipse => l10n.diagramShapeEllipse,
    DiagramShape.diamond => l10n.diagramShapeDiamond,
    DiagramShape.note => l10n.diagramShapeNote,
    DiagramShape.text => l10n.diagramShapeText,
  };
}

extension DiagramColorLabels on DiagramColor? {
  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.noteColorNone,
    DiagramColor.yellow => l10n.noteColorYellow,
    DiagramColor.orange => l10n.noteColorOrange,
    DiagramColor.red => l10n.noteColorRed,
    DiagramColor.pink => l10n.noteColorPink,
    DiagramColor.purple => l10n.noteColorPurple,
    DiagramColor.blue => l10n.noteColorBlue,
    DiagramColor.teal => l10n.noteColorTeal,
    DiagramColor.green => l10n.noteColorGreen,
  };
}

/// Starting boxes of the templates.
abstract final class DiagramTemplates {
  /// Gap between template boxes.
  static const double gap = DiagramLimits.grid * 5;

  static List<String> _split(String list) => list.split('|');

  /// What a new diagram of [kind] starts with; [newId] makes the ids.
  static DiagramDoc doc(
    AppLocalizations l10n,
    DiagramKind kind,
    String Function() newId,
  ) {
    const w = DiagramLimits.nodeWidth;
    const h = DiagramLimits.nodeHeight;
    DiagramNode node(
      String text,
      double x,
      double y, {
      DiagramShape shape = DiagramShape.rounded,
      DiagramColor? color,
      double width = w,
      double height = h,
    }) => DiagramNode(
      id: newId(),
      shape: shape,
      x: x,
      y: y,
      width: width,
      height: height,
      text: text,
      color: color,
    );
    DiagramEdge edge(DiagramNode a, DiagramNode b, [String label = '']) =>
        DiagramEdge(id: newId(), from: a.id, to: b.id, label: label);

    switch (kind) {
      case DiagramKind.blank:
        return const DiagramDoc();
      case DiagramKind.steps:
        final texts = _split(l10n.diagramStepsTexts);
        final nodes = [
          for (final (i, t) in texts.indexed)
            node(t, i * (w + gap), 0, color: i == 0 ? DiagramColor.teal : null),
        ];
        return DiagramDoc(
          nodes: nodes,
          edges: [
            for (var i = 1; i < nodes.length; i++) edge(nodes[i - 1], nodes[i]),
          ],
        );
      case DiagramKind.flow:
        final t = _split(l10n.diagramFlowTexts);
        final labels = _split(l10n.diagramFlowLabels);
        String at(List<String> list, int i) => i < list.length ? list[i] : '';
        const side = w + gap;
        final start = node(
          at(t, 0),
          side / 2,
          0,
          shape: DiagramShape.ellipse,
          color: DiagramColor.green,
        );
        final question = node(
          at(t, 1),
          side / 2,
          h + gap,
          shape: DiagramShape.diamond,
          height: h * 1.5,
          color: DiagramColor.yellow,
        );
        final yes = node(at(t, 2), 0, h * 2.5 + gap * 2);
        final no = node(at(t, 3), side, h * 2.5 + gap * 2);
        return DiagramDoc(
          nodes: [start, question, yes, no],
          edges: [
            edge(start, question),
            edge(question, yes, at(labels, 0)),
            edge(question, no, at(labels, 1)),
          ],
        );
      case DiagramKind.board:
        const colors = [
          DiagramColor.yellow,
          DiagramColor.pink,
          DiagramColor.blue,
          DiagramColor.green,
        ];
        const side = w + DiagramLimits.grid * 2;
        return DiagramDoc(
          nodes: [
            for (final (i, t) in _split(l10n.diagramBoardTexts).indexed)
              node(
                t,
                (i % 2) * side,
                (i ~/ 2) * side,
                shape: DiagramShape.note,
                color: colors[i % colors.length],
                height: w,
              ),
          ],
        );
    }
  }
}
