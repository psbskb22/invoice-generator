import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/gst/gst_calculator.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';

DocumentLine line({
  double quantity = 1,
  required int ratePaise,
  int discountBp = 0,
  int gstRateBp = 1800,
  String? hsnSac,
}) => DocumentLine(
  id: 'l${ratePaise}_$gstRateBp',
  description: 'Item',
  quantity: quantity,
  ratePaise: ratePaise,
  discountBp: discountBp,
  gstRateBp: gstRateBp,
  hsnSac: hsnSac,
);

void main() {
  group('tax mode', () {
    test('same state charges CGST + SGST, other states IGST', () {
      expect(
        GstCalculator.modeFor(
          chargesGst: true,
          supplierStateCode: '29',
          placeOfSupply: '29',
        ),
        TaxMode.intraState,
      );
      expect(
        GstCalculator.modeFor(
          chargesGst: true,
          supplierStateCode: '29',
          placeOfSupply: '27',
        ),
        TaxMode.interState,
      );
    });

    test(
      'no place of supply is treated as local; no GST registration as none',
      () {
        expect(
          GstCalculator.modeFor(
            chargesGst: true,
            supplierStateCode: '29',
            placeOfSupply: null,
          ),
          TaxMode.intraState,
        );
        expect(
          GstCalculator.modeFor(
            chargesGst: false,
            supplierStateCode: '29',
            placeOfSupply: '27',
          ),
          TaxMode.none,
        );
      },
    );
  });

  test('intra-state: 2 × ₹500 less 10%, at 18%', () {
    final totals = GstCalculator.compute([
      line(quantity: 2, ratePaise: 50000, discountBp: 1000),
    ], mode: TaxMode.intraState);
    final l = totals.lines.single;
    expect((l.gross, l.discount, l.taxable), (100000, 10000, 90000));
    expect((l.cgst, l.sgst, l.igst), (8100, 8100, 0));
    expect(totals.grandTotal, 106200);
    expect(totals.roundOff, 0);
  });

  test('inter-state: the same line pays IGST at the full rate', () {
    final totals = GstCalculator.compute([
      line(quantity: 2, ratePaise: 50000, discountBp: 1000),
    ], mode: TaxMode.interState);
    expect((totals.cgst, totals.sgst, totals.igst), (0, 0, 16200));
    expect(totals.grandTotal, 106200);
  });

  test('rounds tax half up per line and rounds the total to the rupee', () {
    // 3 × ₹33.33 = ₹99.99; 2.5% of that is 249.975 paise → 250.
    final totals = GstCalculator.compute([
      line(quantity: 3, ratePaise: 3333, gstRateBp: 500),
    ], mode: TaxMode.intraState);
    expect((totals.cgst, totals.sgst), (250, 250));
    expect(totals.roundOff, 1);
    expect(totals.grandTotal, 10500);
  });

  test('tax-inclusive ₹118 at 18% splits into ₹100 + ₹9 + ₹9', () {
    final totals = GstCalculator.compute(
      [line(ratePaise: 11800)],
      mode: TaxMode.intraState,
      pricesIncludeTax: true,
    );
    final l = totals.lines.single;
    expect((l.taxable, l.cgst, l.sgst), (10000, 900, 900));
    expect(l.total, 11800);
  });

  test('tax-inclusive lines keep exactly the entered total', () {
    // ₹100 including 18%: taxable 84.74, CGST 7.63, SGST 7.63.
    final totals = GstCalculator.compute(
      [line(ratePaise: 10000)],
      mode: TaxMode.intraState,
      pricesIncludeTax: true,
    );
    final l = totals.lines.single;
    expect((l.taxable, l.cgst, l.sgst), (8474, 763, 763));
    expect(l.total, 10000);
    expect(totals.grandTotal, 10000);
  });

  test('a bill of supply charges no tax', () {
    final totals = GstCalculator.compute([
      line(quantity: 2, ratePaise: 12345),
    ], mode: TaxMode.none);
    expect(totals.tax, 0);
    expect(totals.taxable, 24690);
    expect(totals.grandTotal, 24700);
  });

  test('reverse charge shows the tax but leaves it out of the total', () {
    final totals = GstCalculator.compute(
      [line(ratePaise: 100000)],
      mode: TaxMode.intraState,
      reverseCharge: true,
    );
    expect(totals.tax, 18000);
    expect(totals.grandTotal, 100000);
  });

  test('rounding to the rupee can be turned off', () {
    final totals = GstCalculator.compute(
      [line(quantity: 3, ratePaise: 3333, gstRateBp: 500)],
      mode: TaxMode.intraState,
      roundToRupee: false,
    );
    expect(totals.roundOff, 0);
    expect(totals.grandTotal, 10499);
  });

  test('summarises tax by rate and by HSN code', () {
    final totals = GstCalculator.compute([
      line(ratePaise: 10000, gstRateBp: 1800, hsnSac: '8471'),
      line(quantity: 2, ratePaise: 5000, gstRateBp: 500, hsnSac: '4901'),
      line(ratePaise: 20000, gstRateBp: 1800, hsnSac: '8471'),
      line(ratePaise: 1000, gstRateBp: 1800),
    ], mode: TaxMode.interState);

    expect(totals.byRate.map((r) => (r.gstRateBp, r.taxable, r.igst)), [
      (500, 10000, 500),
      (1800, 31000, 5580),
    ]);
    expect(totals.byHsn.map((h) => (h.hsnSac, h.quantity, h.taxable)), [
      ('4901', 2.0, 10000),
      ('8471', 2.0, 30000),
    ]);
  });
}
