import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:just_di/just_di.dart';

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

  /// Opens the system print dialog.
  static Future<void> print(BuildContext context, PrintableDocument p) async {
    final bytes = await _build(context, p);
    if (bytes == null) return;
    await _export.printPdf(bytes, name: p.jobName);
  }

  /// Shares the PDF where there is a share sheet; otherwise saves it.
  static Future<void> export(BuildContext context, PrintableDocument p) async {
    final bytes = await _build(context, p);
    if (bytes == null) return;
    if (_export.canShare) {
      await _export.sharePdf(bytes, fileName: p.fileName);
      return;
    }
    final saved = await _export.save(
      bytes,
      fileName: p.fileName,
      mimeType: FileExportService.pdfMimeType,
    );
    if (saved && context.mounted && !kIsWeb) {
      showMessage(context, 'Saved ${p.fileName}');
    }
  }

  static Future<Uint8List?> _build(
    BuildContext context,
    PrintableDocument p,
  ) async {
    try {
      return await DocumentPdf.build(p);
    } catch (error) {
      if (context.mounted) {
        showMessage(context, 'Could not create the PDF: $error', error: true);
      }
      return null;
    }
  }
}
