import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Opens the image preview of a table, with "Paylaş" (phone) or
/// "PNG olarak kaydet" (desktop).
Future<void> showGridSharePage(BuildContext context, String gridId) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => GridSharePage(gridId: gridId),
      ),
    );

class GridSharePage extends ConsumerStatefulWidget {
  const new({required this.gridId, super.key});

  final String gridId;

  static const ValueKey<String> exportKey = ValueKey('gridShare.export');
  static const ValueKey<String> previewKey = ValueKey('gridShare.preview');

  /// "9-A Ders programı.png" (characters Windows forbids replaced).
  static String fileName(String name) {
    final safe = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-')
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
    return '${safe.isEmpty ? '-' : safe}.png';
  }

  @override
  ConsumerState<GridSharePage> createState() => _GridSharePageState();
}

class _GridSharePageState extends ConsumerState<GridSharePage> {
  final GlobalKey _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _export(String name) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final exporter = ref.read(fileExporterProvider);
    setState(() => _busy = true);
    try {
      final png = await GridImage.capture(_boundary);
      final result = await exporter.export(
        png,
        fileName: GridSharePage.fileName(name),
        type: ExportFileType.png,
        dialogTitle: l10n.tableShareTitle,
      );
      if (result == FileExportResult.saved) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.tableImageSaved)));
      }
    } on Object catch (e, s) {
      debugPrint('Table image export failed: $e\n$s');
      messenger.showSnackBar(SnackBar(content: Text(l10n.tableImageFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final grid = ref.watch(gridProvider(widget.gridId)).value;
    final cells = ref.watch(gridCellsProvider(widget.gridId)).value;
    final saves = ref.watch(fileExporterProvider).savesToFile;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tableShareTitle)),
      body: grid == null || cells == null
          ? const SizedBox.shrink()
          : Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Center(
                      // The preview shrinks to fit; the image keeps 100 %.
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Card(
                          margin: EdgeInsets.zero,
                          clipBehavior: Clip.antiAlias,
                          child: RepaintBoundary(
                            key: _boundary,
                            child: GridSnapshot(
                              key: GridSharePage.previewKey,
                              grid: grid,
                              cells: cells,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.lg,
                    ),
                    child: FilledButton.icon(
                      key: GridSharePage.exportKey,
                      onPressed: _busy ? null : () => _export(grid.name),
                      icon: Icon(
                        saves ? Icons.download_outlined : Icons.share_outlined,
                      ),
                      label: Text(
                        saves ? l10n.tableSaveAction : l10n.tableShareAction,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
