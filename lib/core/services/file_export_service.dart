import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:printing/printing.dart';

/// Saves, shares and prints generated files on every platform.
///
/// Callers build the file in memory; this decides how it leaves the app:
/// a save dialog on desktop and mobile, a download on the web, the share sheet
/// on phones and tablets.
class FileExportService {
  static const pdfMimeType = 'application/pdf';
  static const xlsxMimeType =
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  /// Whether this platform has a system share sheet (Android and iOS).
  bool get canShare =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Lets the user save [bytes] as [fileName]. On the web the browser
  /// downloads it. Returns `false` if the user cancelled.
  Future<bool> save(
    Uint8List bytes, {
    required String fileName,
    required String mimeType,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
    );
    return uri != null;
  }

  /// Opens the share sheet for a PDF where there is one; elsewhere saves it.
  Future<void> sharePdf(Uint8List bytes, {required String fileName}) async {
    if (canShare) {
      await Printing.sharePdf(bytes: bytes, filename: fileName);
    } else {
      await save(bytes, fileName: fileName, mimeType: pdfMimeType);
    }
  }

  /// Opens the platform print dialog for a PDF.
  Future<void> printPdf(Uint8List bytes, {required String name}) async {
    await Printing.layoutPdf(onLayout: (_) async => bytes, name: name);
  }
}
