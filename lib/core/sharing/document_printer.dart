import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'document_printer.g.dart';

/// Sends a PDF to the system print dialog (Android, Windows; iOS/macOS
/// supported by the plugin too).
abstract interface class DocumentPrinter {
  /// `false` when the user closed the dialog without printing.
  Future<bool> printPdf(Uint8List pdf, {required String name});
}

/// [DocumentPrinter] with the printing plugin.
class PlatformDocumentPrinter implements DocumentPrinter {
  const new();

  @override
  Future<bool> printPdf(Uint8List pdf, {required String name}) =>
      Printing.layoutPdf(onLayout: (_) async => pdf, name: name);
}

@Riverpod(keepAlive: true)
DocumentPrinter documentPrinter(Ref ref) => const PlatformDocumentPrinter();

/// One-page PDFs of an image (a table's snapshot).
abstract final class ImagePdf {
  /// Page margin in PDF points (1 cm).
  static const double margin = PdfPageFormat.cm;

  /// An A4 page holding [png] as large as fits: landscape when the image
  /// is wider than tall. [pixelRatio] is how many image pixels make one
  /// logical pixel (the image is never enlarged past that size).
  static Future<Uint8List> of(
    Uint8List png, {
    required String title,
    double pixelRatio = 1,
  }) => pages([png], title: title, pixelRatio: pixelRatio);

  /// One A4 page per image of [pngs] (a presentation), each like [of].
  static Future<Uint8List> pages(
    List<Uint8List> pngs, {
    required String title,
    double pixelRatio = 1,
  }) async {
    final doc = pw.Document(title: title);
    for (final png in pngs) {
      final image = pw.MemoryImage(png);
      final width = (image.width ?? 1) / pixelRatio;
      final height = (image.height ?? 1) / pixelRatio;
      doc.addPage(
        pw.Page(
          pageFormat: width > height
              ? PdfPageFormat.a4.landscape
              : PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(margin),
          build: (_) => pw.Center(
            child: pw.Image(
              image,
              fit: pw.BoxFit.scaleDown,
              width: width,
              height: height,
            ),
          ),
        ),
      );
    }
    return await doc.save();
  }
}
