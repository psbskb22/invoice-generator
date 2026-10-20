import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/gst/gst_calculator.dart';
import '../pdf_fonts.dart';
import '../printable_document.dart';

/// Colours, text styles and the blocks every template is built from.
class PdfKit {
  PdfKit({required this.fonts, required this.accent, required this.fontSize});

  final PdfFonts fonts;
  final PdfColor accent;
  final double fontSize;

  static final ink = PdfColor.fromInt(0xFF111827);
  static final muted = PdfColor.fromInt(0xFF4B5563);
  static final rule = PdfColor.fromInt(0xFFD1D5DB);
  static final frame = PdfColor.fromInt(0xFF6B7280);
  static final stripe = PdfColor.fromInt(0xFFF6F7F9);

  /// [accent] mixed with white: 0 is white, 1 the accent itself.
  PdfColor tint(double amount) => PdfColor(
    1 - (1 - accent.red) * amount,
    1 - (1 - accent.green) * amount,
    1 - (1 - accent.blue) * amount,
  );

  /// Text colour that reads on an [accent] background.
  PdfColor get onAccent => accent.luminance > 0.5 ? ink : PdfColors.white;

  pw.TextStyle get body => pw.TextStyle(fontSize: fontSize, color: ink);
  pw.TextStyle get bold => body.copyWith(fontWeight: pw.FontWeight.bold);
  pw.TextStyle get small => pw.TextStyle(fontSize: fontSize - 1, color: muted);

  /// Upper-case block labels: `BILL TO`.
  pw.TextStyle get caption => pw.TextStyle(
    fontSize: fontSize - 1.5,
    color: muted,
    fontWeight: pw.FontWeight.bold,
    letterSpacing: 0.6,
  );

  /// A4 with the fonts, a diagonal [watermark] and any [decoration] drawn
  /// edge to edge behind the content.
  pw.PageTheme pageTheme({
    String? watermark,
    int watermarkColor = 0xFFEDEEF1,
    pw.EdgeInsets margin = const pw.EdgeInsets.all(32),
    pw.Widget? decoration,
  }) {
    return pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: margin,
      theme: fonts.theme(fontSize: fontSize, ink: ink),
      buildBackground: (context) => pw.FullPage(
        ignoreMargins: true,
        child: pw.Stack(
          fit: pw.StackFit.expand,
          children: [
            ?decoration,
            if (watermark != null)
              pw.Padding(
                padding: const pw.EdgeInsets.all(90),
                child: pw.Watermark.text(
                  watermark,
                  style: pw.TextStyle(
                    color: PdfColor.fromInt(watermarkColor),
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  pw.Widget heading(String text, {PdfColor? color}) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 3),
    child: pw.Text(text.toUpperCase(), style: caption.copyWith(color: color)),
  );

  /// Business name and details. [inline] runs the details together, for
  /// the compact layout.
  pw.Widget supplier(
    PrintableDocument p, {
    required pw.TextStyle nameStyle,
    bool inline = false,
  }) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Text(p.business.displayName, style: nameStyle),
      pw.SizedBox(height: 3),
      if (inline) ...[
        pw.Text(p.supplierAddress.join(', '), style: small),
        if (p.supplierDetails.isNotEmpty)
          pw.Text(p.supplierDetails.join(' · '), style: small),
      ] else
        for (final line in p.supplierLines) pw.Text(line, style: small),
    ],
  );

  /// The recipient. [inline] runs the address together.
  pw.Widget billTo(PrintableDocument p, {bool inline = false}) {
    final party = p.document.party;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        heading('Bill to'),
        if (party == null)
          pw.Text('No customer', style: small)
        else ...[
          pw.Text(party.name, style: bold),
          if (inline) ...[
            pw.Text(party.address.lines.join(', '), style: small),
            if (p.billToDetails.isNotEmpty)
              pw.Text(p.billToDetails.join(' · '), style: small),
          ] else
            for (final line in p.billToLines) pw.Text(line, style: small),
        ],
      ],
    );
  }

  pw.Widget? shipTo(PrintableDocument p, {bool inline = false}) {
    final lines = p.shipToLines;
    if (lines == null) return null;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        heading('Ship to'),
        pw.Text(p.document.party!.name, style: bold),
        if (inline)
          pw.Text(lines.join(', '), style: small)
        else
          for (final line in lines) pw.Text(line, style: small),
      ],
    );
  }

  /// Number, dates, place of supply, reverse charge; leaves out [skip]
  /// labels already printed elsewhere.
  pw.Widget facts(
    PrintableDocument p, {
    Set<String> skip = const {},
    double labelWidth = 80,
  }) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      for (final (label, value) in p.facts)
        if (!skip.contains(label))
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: labelWidth,
                  child: pw.Text(label, style: small),
                ),
                pw.Expanded(child: pw.Text(value, style: bold)),
              ],
            ),
          ),
    ],
  );

  /// The items. Optional columns (HSN/SAC, discount, GST) appear only when
  /// some line uses them.
  pw.Widget lineTable(
    PrintableDocument p, {
    required pw.BoxDecoration headerDecoration,
    required pw.TextStyle headerStyle,
    required pw.TableBorder border,
    bool striped = false,
    double padding = 4,
  }) {
    final columns = <_Column>[
      _Column('#', 18, pw.Alignment.topCenter, (l) => '${l.index}'),
      _Column('Item', null, pw.Alignment.topLeft, (l) => l.description),
      if (p.showHsn)
        _Column('HSN/SAC', 48, pw.Alignment.topLeft, (l) => l.hsnSac),
      _Column('Qty', 52, pw.Alignment.topRight, (l) => l.quantity),
      _Column(p.rateHeader, 62, pw.Alignment.topRight, (l) => l.rate),
      if (p.showDiscount)
        _Column('Disc.', 34, pw.Alignment.topRight, (l) => l.discount),
      if (p.showTax)
        _Column('GST', 34, pw.Alignment.topRight, (l) => l.gstRate),
      _Column(p.amountHeader, 72, pw.Alignment.topRight, (l) => l.amount),
    ];
    final cellPadding = pw.EdgeInsets.symmetric(
      horizontal: 4,
      vertical: padding,
    );

    pw.Widget cell(String text, _Column column, pw.TextStyle style) =>
        pw.Container(
          alignment: column.alignment,
          padding: cellPadding,
          child: pw.Text(
            text,
            style: style,
            textAlign: column.alignment.x > 0
                ? pw.TextAlign.right
                : column.alignment.x < 0
                ? pw.TextAlign.left
                : pw.TextAlign.center,
          ),
        );

    final lines = p.lines;
    return pw.Table(
      border: border,
      columnWidths: {
        for (var i = 0; i < columns.length; i++)
          i: columns[i].width == null
              ? const pw.FlexColumnWidth()
              : pw.FixedColumnWidth(columns[i].width!),
      },
      children: [
        pw.TableRow(
          repeat: true,
          decoration: headerDecoration,
          children: [
            for (final column in columns)
              cell(column.header, column, headerStyle),
          ],
        ),
        for (var i = 0; i < lines.length; i++)
          pw.TableRow(
            decoration: striped && i.isOdd
                ? pw.BoxDecoration(color: stripe)
                : null,
            children: [
              for (final column in columns)
                cell(column.value(lines[i]), column, body),
            ],
          ),
        if (lines.isEmpty)
          pw.TableRow(
            children: [
              for (final column in columns)
                cell(column.header == 'Item' ? 'No items' : '', column, small),
            ],
          ),
      ],
    );
  }

  /// Tax per GST rate, or `null` on a bill of supply.
  pw.Widget? taxSummary(PrintableDocument p) {
    final rows = p.taxRows;
    if (rows.isEmpty) return null;
    final intra = p.totals.mode == TaxMode.intraState;
    final headers = [
      'GST rate',
      'Taxable value',
      if (intra) ...['CGST', p.stateTaxLabel, 'Total tax'] else 'IGST',
    ];

    pw.Widget text(String value, {bool header = false, bool left = false}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: pw.Text(
            value,
            textAlign: left ? pw.TextAlign.left : pw.TextAlign.right,
            style: header
                ? caption
                : small.copyWith(color: ink, fontSize: fontSize - 1),
          ),
        );

    final line = pw.BorderSide(color: rule, width: 0.5);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        heading('Tax summary'),
        pw.Table(
          border: pw.TableBorder(
            top: line,
            bottom: line,
            horizontalInside: line,
          ),
          columnWidths: {0: const pw.FlexColumnWidth(1.3)},
          children: [
            pw.TableRow(
              children: [
                for (var i = 0; i < headers.length; i++)
                  text(headers[i], header: true, left: i == 0),
              ],
            ),
            for (final row in rows)
              pw.TableRow(
                children: [
                  text(
                    intra
                        ? '${row.rate} (${row.halfRate} + ${row.halfRate})'
                        : row.rate,
                    left: true,
                  ),
                  text(row.taxable),
                  if (intra) ...[
                    text(row.cgst),
                    text(row.sgst),
                    text(row.total),
                  ] else
                    text(row.igst),
                ],
              ),
          ],
        ),
      ],
    );
  }

  /// Taxable value, taxes, round-off and the total. [totalDecoration] and
  /// [totalStyle] style the total row.
  pw.Widget totals(
    PrintableDocument p, {
    pw.BoxDecoration? totalDecoration,
    pw.TextStyle? totalStyle,
  }) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      for (final row in p.totalRows)
        if (row.emphasis)
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 4),
            padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
            decoration:
                totalDecoration ??
                pw.BoxDecoration(
                  border: pw.Border(top: pw.BorderSide(color: ink, width: 0.8)),
                ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Text(
                    row.label,
                    style: totalStyle ?? bold.copyWith(fontSize: fontSize + 2),
                  ),
                ),
                pw.Text(
                  row.amount,
                  style: totalStyle ?? bold.copyWith(fontSize: fontSize + 2),
                ),
              ],
            ),
          )
        else
          pw.Padding(
            padding: pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: row.bold ? 3 : 1.5,
            ),
            child: pw.Row(
              children: [
                pw.Expanded(
                  child: pw.Text(
                    row.label,
                    style: row.bold
                        ? bold.copyWith(fontSize: fontSize + 1)
                        : small.copyWith(fontSize: fontSize),
                  ),
                ),
                pw.Text(
                  row.amount,
                  style: row.bold
                      ? bold.copyWith(fontSize: fontSize + 1)
                      : body,
                ),
              ],
            ),
          ),
    ],
  );

  pw.Widget amountInWords(PrintableDocument p) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      heading('Amount in words'),
      pw.Text(p.amountInWords, style: bold),
    ],
  );

  /// UPI QR code and bank details, or `null` when there is nothing to pay
  /// or no way to pay set up.
  pw.Widget? payment(PrintableDocument p, {double qrSize = 76}) {
    final link = p.upiLink;
    final bank = p.bankDetails;
    if (link == null && bank.isEmpty) return null;

    final details = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (link != null) ...[
          heading('Pay by UPI'),
          pw.Text('Scan with any UPI app to pay ${p.amountDue}', style: body),
          pw.Text('UPI ID ${p.business.upiId!.trim()}', style: small),
          if (bank.isNotEmpty) pw.SizedBox(height: 6),
        ],
        if (bank.isNotEmpty) ...[
          heading('Bank transfer'),
          for (final (label, value) in bank)
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(width: 62, child: pw.Text(label, style: small)),
                pw.Expanded(child: pw.Text(value, style: body)),
              ],
            ),
        ],
      ],
    );

    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (link != null) ...[
          pw.BarcodeWidget(
            barcode: pw.Barcode.qrCode(
              errorCorrectLevel: pw.BarcodeQRCorrectionLevel.medium,
            ),
            data: link,
            width: qrSize,
            height: qrSize,
            drawText: false,
            color: ink,
          ),
          pw.SizedBox(width: 10),
        ],
        pw.Expanded(child: details),
      ],
    );
  }

  /// Space to sign for the business.
  pw.Widget signature(PrintableDocument p, {double space = 40}) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.end,
    children: [
      pw.Text(
        'For ${p.business.legalName}',
        style: bold,
        textAlign: pw.TextAlign.right,
      ),
      pw.SizedBox(height: space),
      pw.Container(
        width: 140,
        padding: const pw.EdgeInsets.only(top: 3),
        decoration: pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: frame, width: 0.5)),
        ),
        child: pw.Text(
          'Authorised signatory',
          style: small,
          textAlign: pw.TextAlign.center,
        ),
      ),
    ],
  );

  /// Notes and terms, or `null` when there are none.
  pw.Widget? notes(PrintableDocument p) {
    final notes = p.document.notes?.trim() ?? '';
    final terms = p.document.terms?.trim() ?? '';
    if (notes.isEmpty && terms.isEmpty) return null;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        if (notes.isNotEmpty) ...[
          heading('Notes'),
          pw.Text(notes, style: body),
        ],
        if (notes.isNotEmpty && terms.isNotEmpty) pw.SizedBox(height: 6),
        if (terms.isNotEmpty) ...[
          heading('Terms and conditions'),
          pw.Text(terms, style: small),
        ],
      ],
    );
  }

  /// Statements required on this document, or `null`.
  pw.Widget? declarations(PrintableDocument p) {
    final lines = p.declarations;
    if (lines.isEmpty) return null;
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [for (final line in lines) pw.Text(line, style: small)],
    );
  }

  /// On pages after the first: what this page continues.
  pw.Widget continuation(pw.Context context, PrintableDocument p) {
    if (context.pageNumber == 1) return pw.SizedBox();
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 4),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: rule, width: 0.5)),
      ),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text('${p.title} ${p.number} (continued)', style: bold),
          ),
          pw.Text(p.business.displayName, style: small),
        ],
      ),
    );
  }

  pw.Widget footer(pw.Context context, PrintableDocument p) => pw.Container(
    margin: const pw.EdgeInsets.only(top: 10),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Text(
            '${p.business.displayName} · ${p.title} ${p.number}',
            style: small.copyWith(fontSize: fontSize - 2),
          ),
        ),
        pw.Text(
          'Page ${context.pageNumber} of ${context.pagesCount}',
          style: small.copyWith(fontSize: fontSize - 2),
        ),
      ],
    ),
  );
}

class _Column {
  const _Column(this.header, this.width, this.alignment, this.value);

  final String header;

  /// Points; `null` takes the remaining width.
  final double? width;
  final pw.Alignment alignment;
  final String Function(PrintableLine line) value;
}
