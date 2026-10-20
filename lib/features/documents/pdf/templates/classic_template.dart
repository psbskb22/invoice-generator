import 'package:pdf/widgets.dart' as pw;

import '../printable_document.dart';
import 'pdf_kit.dart';

/// The traditional Indian tax invoice: one ruled frame divided into boxes.
pw.MultiPage classicTemplate(PrintableDocument p, PdfKit k) {
  final side = pw.BorderSide(color: PdfKit.frame, width: 0.6);
  final hairline = pw.BorderSide(color: PdfKit.rule, width: 0.4);

  /// One band of the frame, split into side-by-side cells.
  pw.Widget band(
    List<pw.Widget> cells, {
    List<double>? flex,
    bool top = false,
  }) => pw.Table(
    border: pw.TableBorder(
      left: side,
      right: side,
      bottom: side,
      top: top ? side : pw.BorderSide.none,
      verticalInside: side,
    ),
    columnWidths: {
      for (var i = 0; i < cells.length; i++)
        i: pw.FlexColumnWidth(flex?[i] ?? 1),
    },
    children: [
      pw.TableRow(
        children: [
          for (final cell in cells)
            pw.Padding(padding: const pw.EdgeInsets.all(7), child: cell),
        ],
      ),
    ],
  );

  final shipTo = k.shipTo(p);
  final taxSummary = k.taxSummary(p);
  final payment = k.payment(p);
  final notes = k.notes(p);
  final declarations = k.declarations(p);

  return pw.MultiPage(
    pageTheme: k.pageTheme(
      watermark: p.watermark,
      watermarkColor: p.watermarkColor,
      margin: const pw.EdgeInsets.all(28),
    ),
    header: (context) => k.continuation(context, p),
    footer: (context) => k.footer(context, p),
    build: (context) => [
      band(top: true, [
        pw.Center(
          child: pw.Text(
            p.title.toUpperCase(),
            style: k.bold.copyWith(
              fontSize: k.fontSize + 4,
              color: k.accent,
              letterSpacing: 2,
            ),
          ),
        ),
      ]),
      band(
        flex: [1.25, 0.75],
        [
          k.supplier(
            p,
            nameStyle: k.bold.copyWith(
              fontSize: k.fontSize + 4,
              color: k.accent,
            ),
          ),
          k.facts(p, labelWidth: 78),
        ],
      ),
      band([k.billTo(p), ?shipTo]),
      k.lineTable(
        p,
        headerDecoration: pw.BoxDecoration(color: k.tint(0.12)),
        headerStyle: k.bold.copyWith(fontSize: k.fontSize - 0.5),
        border: pw.TableBorder(
          left: side,
          right: side,
          bottom: side,
          verticalInside: side,
          horizontalInside: hairline,
        ),
      ),
      band(
        flex: [1.25, 0.75],
        [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              k.amountInWords(p),
              if (taxSummary != null) ...[pw.SizedBox(height: 8), taxSummary],
            ],
          ),
          k.totals(p),
        ],
      ),
      band(
        flex: [1.25, 0.75],
        [payment ?? notes ?? pw.SizedBox(), k.signature(p)],
      ),
      if (payment != null && notes != null) band([notes]),
      if (declarations != null)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 6),
          child: declarations,
        ),
    ],
  );
}
