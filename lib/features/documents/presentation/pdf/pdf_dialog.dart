import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../app/widgets/common.dart';
import 'document_pdf_preview.dart';
import 'pdf_actions.dart';

/// Shows a PDF full screen on phones and as a dialog elsewhere, with print
/// and share or save when [fileName] is given.
Future<void> showPdfDialog(
  BuildContext context, {
  required String title,
  required Object content,
  required Future<Uint8List> Function() build,
  String? fileName,
}) {
  return showResponsiveDialog<void>(
    context,
    builder: (context) => Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text(title),
        actions: [
          if (fileName != null) ...[
            IconButton(
              tooltip: 'Print',
              icon: const Icon(Icons.print_outlined),
              onPressed: () =>
                  PdfActions.printPdf(context, build: build, name: title),
            ),
            IconButton(
              tooltip: PdfActions.exportLabel,
              icon: Icon(PdfActions.exportIcon),
              onPressed: () => PdfActions.exportPdf(
                context,
                build: build,
                fileName: fileName,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: PdfPagesPreview(content: content, build: build, label: title),
    ),
  );
}
