import '../../features/documents/domain/document.dart';

/// Which taxes a document charges.
enum TaxMode {
  /// Supplier and place of supply in the same state: CGST + SGST/UTGST,
  /// each at half the rate.
  intraState,

  /// Different states: IGST at the full rate.
  interState,

  /// Composition or unregistered supplier: a bill of supply, no GST.
  none,
}

/// Amounts for one line, in paise.
class LineAmounts {
  const LineAmounts({
    required this.gross,
    required this.discount,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
  });

  /// Quantity × rate, before discount.
  final int gross;
  final int discount;
  final int taxable;
  final int cgst;

  /// SGST, or UTGST in union territories without a legislature.
  final int sgst;
  final int igst;

  int get tax => cgst + sgst + igst;
  int get total => taxable + tax;
}

/// Tax for one GST rate across the document (the rate-wise summary).
class RateSummary {
  const RateSummary({
    required this.gstRateBp,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
  });

  final int gstRateBp;
  final int taxable;
  final int cgst;
  final int sgst;
  final int igst;

  int get tax => cgst + sgst + igst;
}

/// One row of the HSN/SAC summary GST returns ask for.
class HsnSummary {
  const HsnSummary({
    required this.hsnSac,
    required this.gstRateBp,
    required this.quantity,
    required this.taxable,
    required this.tax,
  });

  final String hsnSac;
  final int gstRateBp;
  final double quantity;
  final int taxable;
  final int tax;
}

class DocumentTotals {
  const DocumentTotals({
    required this.mode,
    required this.lines,
    required this.reverseCharge,
    required this.pricesIncludeTax,
    required this.roundOff,
    required this.byRate,
    required this.byHsn,
  });

  final TaxMode mode;

  /// Same order as the document's lines.
  final List<LineAmounts> lines;

  /// Tax is shown but paid by the recipient, so it is not in [grandTotal].
  final bool reverseCharge;

  /// Line rates included tax, so [gross] and [discount] include it too.
  final bool pricesIncludeTax;

  /// Paise added (or taken off) to reach a whole rupee.
  final int roundOff;
  final List<RateSummary> byRate;
  final List<HsnSummary> byHsn;

  int get gross => _sum((line) => line.gross);
  int get discount => _sum((line) => line.discount);
  int get taxable => _sum((line) => line.taxable);
  int get cgst => _sum((line) => line.cgst);
  int get sgst => _sum((line) => line.sgst);
  int get igst => _sum((line) => line.igst);
  int get tax => cgst + sgst + igst;

  /// What the customer pays the supplier.
  int get grandTotal => (reverseCharge ? taxable : taxable + tax) + roundOff;

  int _sum(int Function(LineAmounts line) amount) =>
      lines.fold(0, (total, line) => total + amount(line));
}

/// GST arithmetic for invoices, quotes and credit notes.
///
/// Every amount is whole paise. Tax is worked out per line and rounded half
/// up; CGST and SGST are each computed at half the rate, so they always
/// match. With tax-inclusive prices the line total stays exactly what was
/// entered and the taxable value absorbs the rounding.
abstract final class GstCalculator {
  static TaxMode modeFor({
    required bool chargesGst,
    required String supplierStateCode,
    required String? placeOfSupply,
  }) {
    if (!chargesGst) return TaxMode.none;
    if (placeOfSupply == null || placeOfSupply == supplierStateCode) {
      return TaxMode.intraState;
    }
    return TaxMode.interState;
  }

  static DocumentTotals compute(
    List<DocumentLine> lines, {
    required TaxMode mode,
    bool pricesIncludeTax = false,
    bool reverseCharge = false,
    bool roundToRupee = true,
  }) {
    final amounts = [
      for (final line in lines) _line(line, mode, pricesIncludeTax),
    ];

    final payable = amounts.fold(
      0,
      (total, line) => total + (reverseCharge ? line.taxable : line.total),
    );
    final roundOff = roundToRupee ? _roundToRupee(payable) - payable : 0;

    return DocumentTotals(
      mode: mode,
      lines: amounts,
      reverseCharge: reverseCharge,
      pricesIncludeTax: pricesIncludeTax && mode != TaxMode.none,
      roundOff: roundOff,
      byRate: _byRate(lines, amounts),
      byHsn: _byHsn(lines, amounts),
    );
  }

  static LineAmounts _line(
    DocumentLine line,
    TaxMode mode,
    bool pricesIncludeTax,
  ) {
    final gross = (line.quantity * line.ratePaise).round();
    final discount = _divide(gross * line.discountBp, 10000);
    final net = gross - discount;
    final rate = mode == TaxMode.none ? 0 : line.gstRateBp;

    // Tax-inclusive: back out the taxable value first.
    final base = pricesIncludeTax && rate > 0
        ? _divide(net * 10000, 10000 + rate)
        : net;

    var cgst = 0, sgst = 0, igst = 0;
    switch (mode) {
      case TaxMode.intraState:
        cgst = sgst = _divide(base * rate, 20000);
      case TaxMode.interState:
        igst = _divide(base * rate, 10000);
      case TaxMode.none:
        break;
    }
    final taxable = pricesIncludeTax ? net - cgst - sgst - igst : net;

    return LineAmounts(
      gross: gross,
      discount: discount,
      taxable: taxable,
      cgst: cgst,
      sgst: sgst,
      igst: igst,
    );
  }

  static List<RateSummary> _byRate(
    List<DocumentLine> lines,
    List<LineAmounts> amounts,
  ) {
    final groups = <int, List<LineAmounts>>{};
    for (var i = 0; i < lines.length; i++) {
      (groups[lines[i].gstRateBp] ??= []).add(amounts[i]);
    }
    final rates = groups.keys.toList()..sort();
    return [
      for (final rate in rates)
        RateSummary(
          gstRateBp: rate,
          taxable: groups[rate]!.fold(0, (t, l) => t + l.taxable),
          cgst: groups[rate]!.fold(0, (t, l) => t + l.cgst),
          sgst: groups[rate]!.fold(0, (t, l) => t + l.sgst),
          igst: groups[rate]!.fold(0, (t, l) => t + l.igst),
        ),
    ];
  }

  static List<HsnSummary> _byHsn(
    List<DocumentLine> lines,
    List<LineAmounts> amounts,
  ) {
    final groups = <(String, int), List<int>>{};
    for (var i = 0; i < lines.length; i++) {
      final hsn = lines[i].hsnSac?.trim() ?? '';
      if (hsn.isEmpty) continue;
      (groups[(hsn, lines[i].gstRateBp)] ??= []).add(i);
    }
    final keys = groups.keys.toList()
      ..sort(
        (a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1),
      );
    return [
      for (final key in keys)
        HsnSummary(
          hsnSac: key.$1,
          gstRateBp: key.$2,
          quantity: groups[key]!.fold(0.0, (t, i) => t + lines[i].quantity),
          taxable: groups[key]!.fold(0, (t, i) => t + amounts[i].taxable),
          tax: groups[key]!.fold(0, (t, i) => t + amounts[i].tax),
        ),
    ];
  }

  /// [numerator] / [denominator], rounded half up (for non-negative values).
  static int _divide(int numerator, int denominator) =>
      (2 * numerator + denominator) ~/ (2 * denominator);

  static int _roundToRupee(int paise) => _divide(paise, 100) * 100;
}
