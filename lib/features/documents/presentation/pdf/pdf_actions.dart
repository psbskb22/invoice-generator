import 'package:flutter/foundation.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/widgets/common.dart';
import '../../../../core/services/file_export_service.dart';
import '../../pdf/document_pdf.dart';
import '../../pdf/printable_document.dart';

/// Print, share and save for a document's PDF, with the wording each
/// platform uses.
abstract final class PdfActions {
  static FileExportService get _export => JustDi.get<FileExportService>();

  /// `Share PDF` on phones, `Download PDF` on the web, `Save PDF` elsewhere.
  static String get exportLabel => _export.canShare
      ? 'Share PDF'
      : kIsWeb
      ? 'Download PDF'
      : 'Save PDF';

  static IconData get exportIcon =>
      _export.canShare ? Icons.share_outlined : Icons.download_outlined;

  /// Opens the system print dialog for a document.
  static Future<void> print(BuildContext context, PrintableDocument p) =>
      printPdf(context, build: () => DocumentPdf.build(p), name: p.jobName);

  /// Shares a document's PDF where there is a share sheet; otherwise
  /// saves it.
  static Future<void> export(BuildContext context, PrintableDocument p) =>
      exportPdf(
        context,
        build: () => DocumentPdf.build(p),
        fileName: p.fileName,
      );

  /// Opens the system print dialog for the PDF [build] makes.
  static Future<void> printPdf(
    BuildContext context, {
    required Future<Uint8List> Function() build,
    required String name,
  }) async {
    final bytes = await _build(context, build);
    if (bytes == null) return;
    await _export.printPdf(bytes, name: name);
  }

  /// Shares the PDF [build] makes where there is a share sheet; otherwise
  /// saves it as [fileName].
  static Future<void> exportPdf(
    BuildContext context, {
    required Future<Uint8List> Function() build,
    required String fileName,
  }) async {
    final bytes = await _build(context, build);
    if (bytes == null) return;
    if (_export.canShare) {
      await _export.sharePdf(bytes, fileName: fileName);
      return;
    }
    final saved = await _export.save(
      bytes,
      fileName: fileName,
      mimeType: FileExportService.pdfMimeType,
    );
    if (saved && context.mounted && !kIsWeb) {
      showMessage(context, 'Saved $fileName');
    }
  }

  static Future<Uint8List?> _build(
    BuildContext context,
    Future<Uint8List> Function() build,
  ) async {
    try {
      return await build();
    } catch (error) {
      if (context.mounted) {
        showMessage(context, 'Could not create the PDF: $error', error: true);
      }
      return null;
    }
  }
}
