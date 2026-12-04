import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_painter.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the frames of a diagram one by one, full screen, like slides.
/// Arrow keys, Page Up / Down and space move; Esc closes; on a phone swipe
/// or use the buttons.
class DiagramPresentationPage extends StatefulWidget {
  const new({required this.doc, this.images = const {}, super.key});

  final DiagramDoc doc;
  final Map<String, ui.Image> images;

  static const ValueKey<String> nextKey = ValueKey('present.next');
  static const ValueKey<String> previousKey = ValueKey('present.previous');
  static const ValueKey<String> closeKey = ValueKey('present.close');
  static const ValueKey<String> slideKey = ValueKey('present.slide');

  /// Opens the presentation above everything.
  static Future<void> show(
    BuildContext context,
    DiagramDoc doc, {
    Map<String, ui.Image> images = const {},
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => DiagramPresentationPage(doc: doc, images: images),
    ),
  );

  @override
  State<DiagramPresentationPage> createState() =>
      _DiagramPresentationPageState();
}

class _DiagramPresentationPageState extends State<DiagramPresentationPage> {
  late final List<DiagramNode> _frames = DiagramGeometry.frames(widget.doc);
  int _page = 0;

  void _go(int delta) {
    final next = (_page + delta).clamp(0, _frames.length - 1);
    if (next != _page) setState(() => _page = next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final close = Navigator.of(context).maybePop;
    final frame = _frames.isEmpty ? null : _frames[_page];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.space): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.escape): close,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: GestureDetector(
                    onHorizontalDragEnd: (d) {
                      final v = d.primaryVelocity ?? 0;
                      if (v < 0) _go(1);
                      if (v > 0) _go(-1);
                    },
                    onTap: () => _go(1),
                    child: frame == null
                        ? const SizedBox.expand()
                        : AnimatedSwitcher(
                            duration: AppMotion.normal,
                            child: _Slide(
                              key: ValueKey(frame.id),
                              doc: widget.doc,
                              frame: frame,
                              images: widget.images,
                            ),
                          ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        key: DiagramPresentationPage.closeKey,
                        tooltip: l10n.diagramPresentClose,
                        icon: const Icon(Icons.close),
                        onPressed: close,
                      ),
                      const Spacer(),
                      IconButton(
                        key: DiagramPresentationPage.previousKey,
                        tooltip: l10n.diagramPresentPrevious,
                        icon: const Icon(Icons.chevron_left),
                        onPressed: _page > 0 ? () => _go(-1) : null,
                      ),
                      Text(
                        l10n.diagramPresentPage(_page + 1, _frames.length),
                        style: context.textTheme.labelLarge,
                      ),
                      IconButton(
                        key: DiagramPresentationPage.nextKey,
                        tooltip: l10n.diagramPresentNext,
                        icon: const Icon(Icons.chevron_right),
                        onPressed: _page < _frames.length - 1
                            ? () => _go(1)
                            : null,
                      ),
                      const Spacer(),
                      // Balances the close button.
                      const SizedBox(width: AppSizes.minTapTarget),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One frame, fitted to the screen.
class _Slide extends StatelessWidget {
  const new({
    required this.doc,
    required this.frame,
    required this.images,
    super.key,
  });

  final DiagramDoc doc;
  final DiagramNode frame;
  final Map<String, ui.Image> images;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final r = DiagramGeometry.rectOf(frame);
      final scale = math.min(size.width / r.width, size.height / r.height);
      final shown = Size(r.width * scale, r.height * scale);
      return Center(
        child: SizedBox.fromSize(
          size: shown,
          child: ClipRect(
            child: CustomPaint(
              key: DiagramPresentationPage.slideKey,
              size: shown,
              painter: DiagramPainter(
                doc: doc,
                palette: DiagramPalette.of(context),
                scale: scale,
                pan: -r.topLeft * scale,
                showGrid: false,
                images: images,
                textScaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
        ),
      );
    },
  );
}
