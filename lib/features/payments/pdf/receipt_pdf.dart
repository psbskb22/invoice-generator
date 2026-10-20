import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../documents/pdf/pdf_fonts.dart';
import '../../documents/pdf/printable_document.dart';
import '../../documents/pdf/templates/pdf_kit.dart';
import 'printable_receipt.dart';

/// A one-page payment receipt in the business's colour.
abstract final class ReceiptPdf {
  static Future<Uint8List> build(PrintableReceipt r) async =>
      (await document(r)).save();

  static Future<pw.Document> document(PrintableReceipt r) async {
    final k = PdfKit(
      fonts: await PdfFonts.load(),
      accent: PdfColor.fromInt(
        r.business.accentColor ?? r.template.defaultAccent,
      ),
      fontSize: 10,
    );
    // The invoice's view of the parties: supplier and customer details.
    final p = PrintableDocument.of(r.invoice, r.business);
    final party = r.invoice.party;
    final notes = r.payment.notes;

    pw.Widget rows(List<(String, String)> rows, {double labelWidth = 90}) =>
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            for (final (label, value) in rows)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                child: pw.Row(
                  children: [
                    pw.SizedBox(
                      width: labelWidth,
                      child: pw.Text(label, style: k.small),
                    ),
                    pw.Expanded(child: pw.Text(value, style: k.bold)),
                  ],
                ),
              ),
          ],
        );

    final pdf = pw.Document(
      title: '${r.title} ${r.number}',
      author: r.business.legalName,
      creator: 'Invoice Generator',
      subject: party?.name,
    );
    pdf.addPage(
      pw.Page(
        pageTheme: k.pageTheme(
          margin: const pw.EdgeInsets.fromLTRB(40, 44, 40, 36),
          decoration: pw.Column(
            children: [pw.Container(height: 6, color: k.accent)],
          ),
        ),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: k.supplier(
                    p,
                    nameStyle: k.bold.copyWith(
                      fontSize: k.fontSize + 8,
                      color: k.accent,
                    ),
                  ),
                ),
                pw.SizedBox(width: 24),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      r.title.toUpperCase(),
                      style: k.bold.copyWith(
                        fontSize: k.fontSize + 4,
                        color: PdfKit.muted,
                        letterSpacing: 1.5,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      r.number,
                      style: k.bold.copyWith(fontSize: k.fontSize + 2),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 26),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      k.heading('Received from'),
                      pw.Text(party?.name ?? '—', style: k.bold),
                      for (final line in p.billToLines)
                        pw.Text(line, style: k.small),
                    ],
                  ),
                ),
                pw.SizedBox(width: 24),
                pw.SizedBox(
                  width: 210,
                  child: rows(
                    r.facts.where((f) => f.$1 != 'Receipt no.').toList(),
                    labelWidth: 70,
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 22),
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: k.tint(0.08),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  k.heading('Amount received'),
                  pw.Text(
                    r.amount,
                    style: k.bold.copyWith(
                      fontSize: k.fontSize + 12,
                      color: k.accent,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(r.amountInWords, style: k.body),
                ],
              ),
            ),
            pw.SizedBox(height: 22),
            k.heading('Against invoice'),
            pw.SizedBox(width: 280, child: rows(r.invoiceRows)),
            if (notes != null) ...[
              pw.SizedBox(height: 16),
              k.heading('Notes'),
              pw.Text(notes, style: k.body),
            ],
            pw.SizedBox(height: 40),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.SizedBox(width: 200, child: k.signature(p)),
            ),
          ],
        ),
      ),
    );
    return pdf;
  }
}
