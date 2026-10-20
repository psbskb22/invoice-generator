import 'package:pdf/widgets.dart' as pw;

import '../printable_document.dart';
import 'pdf_kit.dart';

/// Dense layout in smaller type, for documents with many lines.
pw.MultiPage compactTemplate(PrintableDocument p, PdfKit k) {
  final hairline = pw.BorderSide(color: PdfKit.rule, width: 0.3);
  final shipTo = k.shipTo(p, inline: true);
  final taxSummary = k.taxSummary(p);
  final payment = k.payment(p, qrSize: 60);
  final notes = k.notes(p);
  final declarations = k.declarations(p);
  final date = p.facts.firstWhere((fact) => fact.$1 == 'Date').$2;

  return pw.MultiPage(
    pageTheme: k.pageTheme(
      watermark: p.watermark,
      watermarkColor: p.watermarkColor,
      margin: const pw.EdgeInsets.all(24),
    ),
    header: (context) => k.continuation(context, p),
    footer: (context) => k.footer(context, p),
    build: (context) => [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: k.supplier(
              p,
              inline: true,
              nameStyle: k.bold.copyWith(
                fontSize: k.fontSize + 5,
                color: k.accent,
              ),
            ),
          ),
          pw.SizedBox(width: 16),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                p.title.toUpperCase(),
                style: k.bold.copyWith(
                  fontSize: k.fontSize + 3,
                  color: k.accent,
                  letterSpacing: 1,
                ),
              ),
              pw.Text(p.number, style: k.bold),
              pw.Text(date, style: k.small),
            ],
          ),
        ],
      ),
      pw.Container(
        height: 1.2,
        color: k.accent,
        margin: const pw.EdgeInsets.symmetric(vertical: 6),
      ),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: k.billTo(p, inline: true)),
          if (shipTo != null) ...[
            pw.SizedBox(width: 12),
            pw.Expanded(child: shipTo),
          ],
          pw.SizedBox(width: 12),
          pw.SizedBox(
            width: 170,
            child: k.facts(p, skip: {p.numberLabel, 'Date'}, labelWidth: 74),
          ),
        ],
      ),
      pw.SizedBox(height: 8),
      k.lineTable(
        p,
        headerDecoration: pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: k.accent, width: 0.8),
            bottom: pw.BorderSide(color: k.accent, width: 0.8),
          ),
        ),
        headerStyle: k.bold.copyWith(
          fontSize: k.fontSize - 0.5,
          color: k.accent,
        ),
        border: pw.TableBorder(horizontalInside: hairline, bottom: hairline),
        padding: 2.5,
      ),
      pw.SizedBox(height: 8),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                k.amountInWords(p),
                if (taxSummary != null) ...[pw.SizedBox(height: 6), taxSummary],
                if (payment != null) ...[pw.SizedBox(height: 8), payment],
              ],
            ),
          ),
          pw.SizedBox(width: 18),
          pw.SizedBox(
            width: 190,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                k.totals(
                  p,
                  totalDecoration: pw.BoxDecoration(
                    border: pw.Border(
                      top: pw.BorderSide(color: k.accent, width: 1),
                    ),
                  ),
                  totalStyle: k.bold.copyWith(
                    fontSize: k.fontSize + 2,
                    color: k.accent,
                  ),
                ),
                pw.SizedBox(height: 16),
                k.signature(p, space: 28),
              ],
            ),
          ),
        ],
      ),
      if (notes != null) ...[pw.SizedBox(height: 10), notes],
      if (declarations != null) ...[pw.SizedBox(height: 6), declarations],
    ],
  );
}
