import '../../../core/gst/gst_calculator.dart';
import '../../documents/domain/document.dart';
import '../../documents/domain/document_numbering.dart';
import 'report_data.dart';
import 'report_period.dart';

/// Inter-state invoices to unregistered buyers above this value are listed
/// one by one in GSTR-1 B2CL: ₹1 lakh since 1 August 2024.
const b2clThresholdPaise = 10000000;

/// One document's supplies at one GST rate: the row GSTR-1 asks for.
class RateLine {
  const RateLine({required this.document, required this.rate, this.original});

  final TaxedDocument document;
  final RateSummary rate;

  /// For a credit note, the invoice it is against.
  final Document? original;
}

/// Unregistered sales within a state, or small inter-state ones, added up
/// by place of supply and rate (GSTR-1 B2CS).
class B2csLine {
  B2csLine(this.placeOfSupply, this.rateBp);

  final String placeOfSupply;
  final int rateBp;
  int taxable = 0;
  int cgst = 0;
  int sgst = 0;
  int igst = 0;
}

/// Goods or services of one HSN/SAC code, unit and rate (GSTR-1 table 12).
class HsnLine {
  HsnLine(this.hsnSac, this.unit, this.rateBp);

  /// Empty when lines were entered without a code.
  final String hsnSac;
  final String unit;
  final int rateBp;
  double quantity = 0;
  int value = 0;
  int taxable = 0;
  int cgst = 0;
  int sgst = 0;
  int igst = 0;
}

/// The numbers used in one series (GSTR-1 table 13).
class SeriesLine {
  const SeriesLine({
    required this.label,
    required this.from,
    required this.to,
    required this.total,
    required this.cancelled,
  });

  final String label;
  final String from;
  final String to;
  final int total;
  final int cancelled;
}

/// What goes into GSTR-1 for a period. Filing stays with the GST portal or
/// an accountant; this gathers the figures.
class Gstr1 {
  Gstr1._(this.period);

  factory Gstr1.of(ReportData data, ReportPeriod period) {
    final report = Gstr1._(period);
    final b2cs = <(String, int), B2csLine>{};
    final hsn = <bool, Map<(String, String, int), HsnLine>>{
      true: {},
      false: {},
    };

    bool isB2cl(TaxedDocument invoice) =>
        !invoice.isRegistered &&
        invoice.isInterState &&
        invoice.totals.grandTotal > b2clThresholdPaise;

    void addB2cs(TaxedDocument d, int sign) {
      for (final rate in d.totals.byRate) {
        final line = b2cs[(d.document.placeOfSupply ?? '', rate.gstRateBp)] ??=
            B2csLine(d.document.placeOfSupply ?? '', rate.gstRateBp);
        line.taxable += sign * rate.taxable;
        line.cgst += sign * rate.cgst;
        line.sgst += sign * rate.sgst;
        line.igst += sign * rate.igst;
      }
    }

    void addHsn(TaxedDocument d, int sign) {
      final lines = hsn[d.isRegistered]!;
      for (var i = 0; i < d.document.lines.length; i++) {
        final source = d.document.lines[i];
        final amounts = d.totals.lines[i];
        final code = source.hsnSac?.trim() ?? '';
        final line = lines[(code, source.unit, source.gstRateBp)] ??= HsnLine(
          code,
          source.unit,
          source.gstRateBp,
        );
        line.quantity += sign * source.quantity;
        line.value += sign * amounts.total;
        line.taxable += sign * amounts.taxable;
        line.cgst += sign * amounts.cgst;
        line.sgst += sign * amounts.sgst;
        line.igst += sign * amounts.igst;
      }
    }

    for (final invoice in data.invoicesIn(period)) {
      addHsn(invoice, 1);
      if (invoice.isRegistered) {
        report.b2b.addAll(_rateLines(invoice));
      } else if (isB2cl(invoice)) {
        report.b2cl.addAll(_rateLines(invoice));
      } else {
        addB2cs(invoice, 1);
      }
    }
    for (final note in data.creditNotesIn(period)) {
      addHsn(note, -1);
      final originalId = note.document.relatedId;
      final original = originalId == null ? null : data.all[originalId];
      if (note.isRegistered) {
        report.cdnr.addAll(_rateLines(note, original: original));
        continue;
      }
      final originalTaxed = original == null
          ? null
          : data.invoices
                .where((i) => i.document.id == original.id)
                .firstOrNull;
      if (originalTaxed != null && isB2cl(originalTaxed)) {
        report.cdnur.addAll(_rateLines(note, original: original));
      } else {
        // Credit notes on small B2C sales are netted off in B2CS.
        addB2cs(note, -1);
      }
    }

    int byDate(RateLine a, RateLine b) {
      final x = a.document.document, y = b.document.document;
      final byDay = x.issueDate.compareTo(y.issueDate);
      return byDay != 0 ? byDay : (x.number ?? '').compareTo(y.number ?? '');
    }

    for (final lines in [report.b2b, report.b2cl, report.cdnr, report.cdnur]) {
      lines.sort(byDate);
    }
    report.b2cs.addAll(
      b2cs.values.toList()..sort(
        (a, b) => a.placeOfSupply == b.placeOfSupply
            ? a.rateBp.compareTo(b.rateBp)
            : a.placeOfSupply.compareTo(b.placeOfSupply),
      ),
    );
    int byCode(HsnLine a, HsnLine b) => a.hsnSac == b.hsnSac
        ? a.rateBp.compareTo(b.rateBp)
        : a.hsnSac.compareTo(b.hsnSac);
    report.hsnB2b.addAll(hsn[true]!.values.toList()..sort(byCode));
    report.hsnB2c.addAll(hsn[false]!.values.toList()..sort(byCode));
    report.series.addAll(_series(data, period));
    return report;
  }

  final ReportPeriod period;
  final List<RateLine> b2b = [];
  final List<RateLine> b2cl = [];
  final List<B2csLine> b2cs = [];

  /// Credit notes to registered customers.
  final List<RateLine> cdnr = [];

  /// Credit notes to unregistered customers on B2CL invoices.
  final List<RateLine> cdnur = [];
  final List<HsnLine> hsnB2b = [];
  final List<HsnLine> hsnB2c = [];
  final List<SeriesLine> series = [];

  /// Lines entered without an HSN/SAC code, which GSTR-1 needs.
  bool get hasMissingHsn =>
      [...hsnB2b, ...hsnB2c].any((line) => line.hsnSac.isEmpty);

  static List<RateLine> _rateLines(TaxedDocument d, {Document? original}) => [
    for (final rate in d.totals.byRate)
      RateLine(document: d, rate: rate, original: original),
  ];

  static List<SeriesLine> _series(ReportData data, ReportPeriod period) {
    final lines = <SeriesLine>[];
    for (final (type, label) in [
      (DocumentType.invoice, 'Invoices for outward supply'),
      (DocumentType.creditNote, 'Credit notes'),
    ]) {
      final numbered = [
        for (final document in data.all.values)
          if (document.type == type &&
              document.number != null &&
              period.contains(document.issueDate))
            document,
      ];
      if (numbered.isEmpty) continue;
      // Order by running number within each financial year's series.
      int sequence(Document d) =>
          DocumentNumbering.sequenceOf(
            d.number!,
            d.number!.split('/').first,
            d.financialYear ?? '',
          ) ??
          0;
      numbered.sort((a, b) {
        final byYear = (a.financialYear ?? '').compareTo(b.financialYear ?? '');
        return byYear != 0 ? byYear : sequence(a).compareTo(sequence(b));
      });
      lines.add(
        SeriesLine(
          label: label,
          from: numbered.first.number!,
          to: numbered.last.number!,
          total: numbered.length,
          cancelled: numbered
              .where((d) => d.status == DocumentStatus.voided)
              .length,
        ),
      );
    }
    return lines;
  }
}

/// Inter-state sales to unregistered buyers in one state (GSTR-3B 3.2).
class InterStateLine {
  InterStateLine(this.placeOfSupply);

  final String placeOfSupply;
  int taxable = 0;
  int igst = 0;
}

/// The outward-supply figures of GSTR-3B for a period, net of credit
/// notes. Input tax credit is not tracked, so table 4 is left to you.
class Gstr3b {
  Gstr3b._(this.period);

  factory Gstr3b.of(ReportData data, ReportPeriod period) {
    final report = Gstr3b._(period);
    final interState = <String, InterStateLine>{};

    void add(TaxedDocument d, int sign) {
      if (d.document.reverseCharge) {
        report.reverseChargeTaxable += sign * d.totals.taxable;
        return;
      }
      for (final rate in d.totals.byRate) {
        if (rate.gstRateBp == 0) {
          report.nilRatedTaxable += sign * rate.taxable;
          continue;
        }
        report.taxable += sign * rate.taxable;
        report.igst += sign * rate.igst;
        report.cgst += sign * rate.cgst;
        report.sgst += sign * rate.sgst;
        if (!d.isRegistered && d.isInterState) {
          final line = interState[d.document.placeOfSupply ?? ''] ??=
              InterStateLine(d.document.placeOfSupply ?? '');
          line.taxable += sign * rate.taxable;
          line.igst += sign * rate.igst;
        }
      }
    }

    for (final invoice in data.invoicesIn(period)) {
      add(invoice, 1);
    }
    for (final note in data.creditNotesIn(period)) {
      add(note, -1);
    }
    report.interStateUnregistered.addAll(
      interState.values.toList()
        ..sort((a, b) => a.placeOfSupply.compareTo(b.placeOfSupply)),
    );
    return report;
  }

  final ReportPeriod period;

  /// 3.1(a): taxable outward supplies other than nil-rated and reverse
  /// charge.
  int taxable = 0;
  int igst = 0;
  int cgst = 0;
  int sgst = 0;

  /// 3.1(c): supplies at 0%.
  int nilRatedTaxable = 0;

  /// Supplies on which the recipient pays the tax.
  int reverseChargeTaxable = 0;

  /// 3.2: inter-state supplies to unregistered persons, by state.
  final List<InterStateLine> interStateUnregistered = [];

  int get tax => igst + cgst + sgst;
}
