import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_layout.dart';
import 'package:material_ui/material_ui.dart';

extension DiagramKindLabels on DiagramKind {
  IconData get icon => switch (this) {
    DiagramKind.blank => Icons.draw_outlined,
    DiagramKind.steps => Icons.linear_scale,
    DiagramKind.flow => Icons.account_tree_outlined,
    DiagramKind.board => Icons.sticky_note_2_outlined,
    DiagramKind.mindMap => Icons.hub_outlined,
    DiagramKind.familyTree => Icons.family_restroom,
    DiagramKind.decision => Icons.alt_route,
    DiagramKind.orgChart => Icons.groups_outlined,
    DiagramKind.presentation => Icons.slideshow_outlined,
    DiagramKind.umlClass => Icons.view_agenda_outlined,
    DiagramKind.useCase => Icons.person_outline,
    DiagramKind.erDiagram => Icons.storage_outlined,
  };

  /// Template name, also the default name of a new diagram.
  String label(AppLocalizations l10n) => switch (this) {
    DiagramKind.blank => l10n.diagramKindBlank,
    DiagramKind.steps => l10n.diagramKindSteps,
    DiagramKind.flow => l10n.diagramKindFlow,
    DiagramKind.board => l10n.diagramKindBoard,
    DiagramKind.mindMap => l10n.diagramKindMindMap,
    DiagramKind.familyTree => l10n.diagramKindFamilyTree,
    DiagramKind.decision => l10n.diagramKindDecision,
    DiagramKind.orgChart => l10n.diagramKindOrgChart,
    DiagramKind.presentation => l10n.diagramKindPresentation,
    DiagramKind.umlClass => l10n.diagramKindUmlClass,
    DiagramKind.useCase => l10n.diagramKindUseCase,
    DiagramKind.erDiagram => l10n.diagramKindErDiagram,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    DiagramKind.blank => l10n.diagramKindBlankHint,
    DiagramKind.steps => l10n.diagramKindStepsHint,
    DiagramKind.flow => l10n.diagramKindFlowHint,
    DiagramKind.board => l10n.diagramKindBoardHint,
    DiagramKind.mindMap => l10n.diagramKindMindMapHint,
    DiagramKind.familyTree => l10n.diagramKindFamilyTreeHint,
    DiagramKind.decision => l10n.diagramKindDecisionHint,
    DiagramKind.orgChart => l10n.diagramKindOrgChartHint,
    DiagramKind.presentation => l10n.diagramKindPresentationHint,
    DiagramKind.umlClass => l10n.diagramKindUmlClassHint,
    DiagramKind.useCase => l10n.diagramKindUseCaseHint,
    DiagramKind.erDiagram => l10n.diagramKindErDiagramHint,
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
    DiagramShape.image => Icons.image_outlined,
    DiagramShape.classBox => Icons.view_agenda_outlined,
    DiagramShape.actor => Icons.accessibility_new,
    DiagramShape.frame => Icons.crop_landscape,
  };

  String label(AppLocalizations l10n) => switch (this) {
    DiagramShape.rectangle => l10n.diagramShapeRectangle,
    DiagramShape.rounded => l10n.diagramShapeRounded,
    DiagramShape.ellipse => l10n.diagramShapeEllipse,
    DiagramShape.diamond => l10n.diagramShapeDiamond,
    DiagramShape.note => l10n.diagramShapeNote,
    DiagramShape.text => l10n.diagramShapeText,
    DiagramShape.image => l10n.diagramShapeImage,
    DiagramShape.classBox => l10n.diagramShapeClass,
    DiagramShape.actor => l10n.diagramShapeActor,
    DiagramShape.frame => l10n.diagramShapeFrame,
  };

  /// Size of a new box of this shape.
  (double, double) get defaultSize => switch (this) {
    DiagramShape.note => (DiagramLimits.nodeWidth, DiagramLimits.nodeWidth),
    DiagramShape.text => (DiagramLimits.nodeWidth, DiagramLimits.grid * 3),
    DiagramShape.diamond => (
      DiagramLimits.nodeWidth,
      DiagramLimits.nodeHeight * 1.5,
    ),
    DiagramShape.image => (
      DiagramLimits.nodeWidth * 1.5,
      DiagramLimits.nodeWidth,
    ),
    DiagramShape.classBox => (DiagramLimits.grid * 12, DiagramLimits.grid * 9),
    DiagramShape.actor => (DiagramLimits.grid * 4, DiagramLimits.grid * 7),
    DiagramShape.frame => (
      DiagramTemplates.slideWidth,
      DiagramTemplates.slideHeight,
    ),
    _ => (DiagramLimits.nodeWidth, DiagramLimits.nodeHeight),
  };
}

extension DiagramHeadLabels on DiagramHead? {
  /// `null`: no head.
  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.diagramHeadNone,
    DiagramHead.arrow => l10n.diagramHeadArrow,
    DiagramHead.triangle => l10n.diagramHeadTriangle,
    DiagramHead.diamond => l10n.diagramHeadDiamond,
    DiagramHead.openDiamond => l10n.diagramHeadOpenDiamond,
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

  /// A presentation frame (16:9).
  static const double slideWidth = DiagramLimits.grid * 40;
  static const double slideHeight = DiagramLimits.grid * 22.5;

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
    // Tree templates: lines without arrow heads.
    DiagramEdge line(
      DiagramNode a,
      DiagramNode b, {
      DiagramLineStyle style = DiagramLineStyle.straight,
    }) => DiagramEdge(
      id: newId(),
      from: a.id,
      to: b.id,
      lineStyle: style,
      arrowEnd: false,
    );
    String at(List<String> list, int i) => i < list.length ? list[i] : '';
    DiagramDoc arranged(DiagramDoc doc) =>
        DiagramLayout.arrange(doc, DiagramLayout.styleFor(kind));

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
      case DiagramKind.mindMap:
        final t = _split(l10n.diagramMindMapTexts);
        final root = node(
          at(t, 0),
          0,
          0,
          shape: DiagramShape.ellipse,
          color: DiagramColor.teal,
          width: w + DiagramLimits.grid * 2,
        );
        const branchColors = [
          DiagramColor.yellow,
          DiagramColor.pink,
          DiagramColor.blue,
          DiagramColor.green,
        ];
        final branches = [
          for (final (i, text) in t.skip(1).indexed)
            node(
              text,
              0,
              0,
              color: branchColors[i % branchColors.length],
              height: h - DiagramLimits.grid,
            ),
        ];
        return arranged(
          DiagramDoc(
            nodes: [root, ...branches],
            edges: [for (final b in branches) line(root, b)],
          ),
        );
      case DiagramKind.familyTree:
        final t = _split(l10n.diagramFamilyTexts);
        const wide = w + DiagramLimits.grid * 3;
        final grand = node(at(t, 0), 0, 0, width: wide);
        final parents = node(at(t, 1), 0, 0, width: wide);
        final aunt = node(at(t, 2), 0, 0);
        final me = node(at(t, 3), 0, 0, color: DiagramColor.teal);
        final sibling = node(at(t, 4), 0, 0);
        final cousin = node(at(t, 5), 0, 0);
        const elbow = DiagramLineStyle.elbow;
        return arranged(
          DiagramDoc(
            nodes: [grand, parents, aunt, me, sibling, cousin],
            edges: [
              line(grand, parents, style: elbow),
              line(grand, aunt, style: elbow),
              line(parents, me, style: elbow),
              line(parents, sibling, style: elbow),
              line(aunt, cousin, style: elbow),
            ],
          ),
        );
      case DiagramKind.decision:
        final t = _split(l10n.diagramDecisionTexts);
        final question = node(
          at(t, 0),
          0,
          0,
          shape: DiagramShape.diamond,
          color: DiagramColor.yellow,
          width: w + DiagramLimits.grid * 2,
          height: h * 1.5,
        );
        final a = node(at(t, 1), 0, 0);
        final b = node(at(t, 2), 0, 0);
        DiagramNode pro() => node(
          at(t, 3),
          0,
          0,
          shape: DiagramShape.note,
          color: DiagramColor.green,
        );
        DiagramNode con() => node(
          at(t, 4),
          0,
          0,
          shape: DiagramShape.note,
          color: DiagramColor.red,
        );
        final notes = [pro(), con(), pro(), con()];
        return arranged(
          DiagramDoc(
            nodes: [question, a, b, ...notes],
            edges: [
              edge(question, a),
              edge(question, b),
              line(a, notes[0]),
              line(a, notes[1]),
              line(b, notes[2]),
              line(b, notes[3]),
            ],
          ),
        );
      case DiagramKind.orgChart:
        final t = _split(l10n.diagramOrgTexts);
        final head = node(
          at(t, 0),
          0,
          0,
          shape: DiagramShape.rectangle,
          color: DiagramColor.blue,
        );
        final teams = [
          node(at(t, 1), 0, 0, shape: DiagramShape.rectangle),
          node(at(t, 2), 0, 0, shape: DiagramShape.rectangle),
        ];
        final members = [
          for (var i = 0; i < 4; i++)
            node(at(t, 3), 0, 0, height: h - DiagramLimits.grid),
        ];
        const elbow = DiagramLineStyle.elbow;
        return arranged(
          DiagramDoc(
            nodes: [head, ...teams, ...members],
            edges: [
              for (final team in teams) line(head, team, style: elbow),
              for (final (i, m) in members.indexed)
                line(teams[i ~/ 2], m, style: elbow),
            ],
          ),
        );
      case DiagramKind.presentation:
        final t = _split(l10n.diagramPresentationTexts);
        const w = slideWidth;
        const h = slideHeight;
        final nodes = <DiagramNode>[];
        for (var i = 0; i < 3; i++) {
          final x = i * (w + gap);
          nodes
            ..add(
              node(
                at(t, i),
                x,
                0,
                shape: DiagramShape.frame,
                width: w,
                height: h,
              ),
            )
            ..add(
              node(
                at(t, 3),
                x + DiagramLimits.grid * 4,
                DiagramLimits.grid * 6,
                shape: DiagramShape.text,
                width: w - DiagramLimits.grid * 8,
                height: DiagramLimits.grid * 4,
              ),
            );
        }
        return DiagramDoc(nodes: nodes);
      case DiagramKind.umlClass:
        final t = _split(l10n.diagramUmlTexts);
        const sep = DiagramText.separator;
        const cw = DiagramLimits.grid * 12;
        final base = node(
          [at(t, 0), sep, at(t, 1), at(t, 2), sep, at(t, 3)].join('\n'),
          cw / 2 + gap / 2,
          0,
          shape: DiagramShape.classBox,
          width: cw,
          height: DiagramLimits.grid * 9,
        );
        DiagramNode sub(String name, String method, double x) => node(
          [name, sep, sep, method].join('\n'),
          x,
          DiagramLimits.grid * 9 + gap * 1.5,
          shape: DiagramShape.classBox,
          width: cw,
          height: DiagramLimits.grid * 7,
        );
        final a = sub(at(t, 4), at(t, 5), 0);
        final b = sub(at(t, 6), at(t, 7), cw + gap);
        DiagramEdge inherits(DiagramNode child) => DiagramEdge(
          id: newId(),
          from: child.id,
          to: base.id,
          lineStyle: DiagramLineStyle.elbow,
          headEnd: DiagramHead.triangle,
        );
        return DiagramDoc(
          nodes: [base, a, b],
          edges: [inherits(a), inherits(b)],
        );
      case DiagramKind.useCase:
        final t = _split(l10n.diagramUseCaseTexts);
        const boundaryX = DiagramLimits.grid * 10;
        final cases = [
          for (var i = 0; i < 3; i++)
            node(
              at(t, 2 + i),
              boundaryX + DiagramLimits.grid * 4,
              DiagramLimits.grid * 4 + i * (h + DiagramLimits.grid * 2),
              shape: DiagramShape.ellipse,
              width: w + DiagramLimits.grid * 2,
            ),
        ];
        final system = node(
          at(t, 0),
          boundaryX,
          0,
          shape: DiagramShape.frame,
          width: w + DiagramLimits.grid * 10,
          height: DiagramLimits.grid * 6 + 3 * (h + DiagramLimits.grid * 2),
        );
        final actor = node(
          at(t, 1),
          0,
          cases[1].y - DiagramLimits.grid,
          shape: DiagramShape.actor,
          width: DiagramLimits.grid * 4,
          height: DiagramLimits.grid * 7,
        );
        return DiagramDoc(
          nodes: [system, actor, ...cases],
          edges: [for (final c in cases) line(actor, c)],
        );
      case DiagramKind.erDiagram:
        final t = _split(l10n.diagramErTexts);
        const sep = DiagramText.separator;
        const tw = DiagramLimits.grid * 11;
        DiagramNode table(int from, double x) => node(
          [
            at(t, from),
            sep,
            at(t, from + 1),
            at(t, from + 2),
            at(t, from + 3),
          ].join('\n'),
          x,
          0,
          shape: DiagramShape.classBox,
          width: tw,
          height: DiagramLimits.grid * 8,
        );
        final customer = table(0, 0);
        final order = table(4, tw + gap * 2);
        return DiagramDoc(
          nodes: [customer, order],
          edges: [
            DiagramEdge(
              id: newId(),
              from: customer.id,
              to: order.id,
              arrowEnd: false,
              startLabel: '1',
              endLabel: '0..*',
            ),
          ],
        );
    }
  }
}
