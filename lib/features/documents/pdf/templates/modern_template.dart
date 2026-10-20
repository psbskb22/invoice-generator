import 'package:pdf/widgets.dart' as pw;

import '../printable_document.dart';
import 'pdf_kit.dart';

/// Open layout under a band of the accent colour, with a filled table
/// header and total.
pw.MultiPage modernTemplate(PrintableDocument p, PdfKit k) {
  final hairline = pw.BorderSide(color: PdfKit.rule, width: 0.4);
  final shipTo = k.shipTo(p);
  final taxSummary = k.taxSummary(p);
  final payment = k.payment(p, qrSize: 82);
  final notes = k.notes(p);
  final declarations = k.declarations(p);

  return pw.MultiPage(
    pageTheme: k.pageTheme(
      watermark: p.watermark,
      watermarkColor: p.watermarkColor,
      margin: const pw.EdgeInsets.fromLTRB(36, 40, 36, 30),
      decoration: pw.Column(
        children: [pw.Container(height: 8, color: k.accent)],
      ),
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
              nameStyle: k.bold.copyWith(
                fontSize: k.fontSize + 9,
                color: k.accent,
              ),
            ),
          ),
          pw.SizedBox(width: 24),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                p.title.toUpperCase(),
                style: k.bold.copyWith(
                  fontSize: k.fontSize + 6,
                  color: PdfKit.muted,
                  letterSpacing: 1.5,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                p.number,
                style: k.bold.copyWith(fontSize: k.fontSize + 2),
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 22),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(child: k.billTo(p)),
          if (shipTo != null) ...[
            pw.SizedBox(width: 16),
            pw.Expanded(child: shipTo),
          ],
          pw.SizedBox(width: 16),
          pw.SizedBox(
            width: 190,
            child: k.facts(p, skip: {p.numberLabel}, labelWidth: 84),
          ),
        ],
      ),
      pw.SizedBox(height: 18),
      k.lineTable(
        p,
        headerDecoration: pw.BoxDecoration(color: k.accent),
        headerStyle: k.bold.copyWith(
          fontSize: k.fontSize - 0.5,
          color: k.onAccent,
        ),
        border: pw.TableBorder(horizontalInside: hairline, bottom: hairline),
        striped: true,
        padding: 5,
      ),
      pw.SizedBox(height: 12),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                k.amountInWords(p),
                if (taxSummary != null) ...[
                  pw.SizedBox(height: 10),
                  taxSummary,
                ],
              ],
            ),
          ),
          pw.SizedBox(width: 28),
          pw.SizedBox(
            width: 210,
            child: k.totals(
              p,
              totalDecoration: pw.BoxDecoration(
                color: k.accent,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(3)),
              ),
              totalStyle: k.bold.copyWith(
                fontSize: k.fontSize + 2,
                color: k.onAccent,
              ),
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 20),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            child: payment == null
                ? notes ?? pw.SizedBox()
                : pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: k.tint(0.07),
                      borderRadius: const pw.BorderRadius.all(
                        pw.Radius.circular(4),
                      ),
                    ),
                    child: payment,
                  ),
          ),
          pw.SizedBox(width: 28),
          pw.SizedBox(width: 170, child: k.signature(p)),
        ],
      ),
      if (payment != null && notes != null) ...[pw.SizedBox(height: 16), notes],
      if (declarations != null) ...[pw.SizedBox(height: 10), declarations],
    ],
  );
}
