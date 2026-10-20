import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'pdf_fonts.dart';
import 'pdf_template.dart';
import 'printable_document.dart';
import 'templates/classic_template.dart';
import 'templates/compact_template.dart';
import 'templates/modern_template.dart';
import 'templates/pdf_kit.dart';

/// Turns a document into PDF bytes in its template.
abstract final class DocumentPdf {
  /// [accent] (ARGB) overrides the business colour, for previews in
  /// settings.
  static Future<Uint8List> build(PrintableDocument p, {int? accent}) async =>
      (await document(p, accent: accent)).save();

  /// The laid-out document, before it is turned into bytes.
  static Future<pw.Document> document(
    PrintableDocument p, {
    int? accent,
  }) async {
    final template = p.template;
    final kit = PdfKit(
      fonts: await PdfFonts.load(),
      accent: PdfColor.fromInt(
        accent ?? p.business.accentColor ?? template.defaultAccent,
      ),
      fontSize: template.fontSize,
    );

    final pdf = pw.Document(
      title: '${p.title} ${p.number}',
      author: p.business.legalName,
      creator: 'Invoice Generator',
      subject: p.document.party?.name,
    );
    pdf.addPage(switch (template) {
      PdfTemplate.classic => classicTemplate(p, kit),
      PdfTemplate.modern => modernTemplate(p, kit),
      PdfTemplate.compact => compactTemplate(p, kit),
    });
    return pdf;
  }
}
