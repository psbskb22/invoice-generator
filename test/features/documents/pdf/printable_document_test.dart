import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/documents/pdf/pdf_template.dart';
import 'package:invoice_generator/features/documents/pdf/printable_document.dart';

final business = Business(
  id: 'b1',
  ownerUid: 'u1',
  legalName: 'Acme Traders Pvt Ltd',
  tradeName: 'Acme',
  gstin: '29AABCA1234F1Z5',
  stateCode: '29',
  address: const Address(city: 'Bengaluru', stateCode: '29'),
  upiId: 'acme@okicici',
  createdAt: DateTime(2026),
);

Business registered(GstRegistration registration) => Business.fromJson({
  ...business.toJson(),
  'registration': registration.name,
});

const karnataka = Party(
  name: 'Globex',
  gstin: '29AAPFU0939F1ZV',
  address: Address(city: 'Mysuru', stateCode: '29'),
);

Document document({
  DocumentType type = DocumentType.invoice,
  DocumentStatus status = DocumentStatus.issued,
  String? number = 'INV/2026-27/0001',
  String placeOfSupply = '29',
  Party party = karnataka,
  bool reverseCharge = false,
  bool pricesIncludeTax = false,
  List<DocumentLine>? lines,
  String? templateId,
}) => Document(
  id: 'd1',
  type: type,
  number: number,
  issueDate: DateTime.utc(2026, 10, 21),
  dueDate: DateTime.utc(2026, 11, 20),
  party: party,
  placeOfSupply: placeOfSupply,
  reverseCharge: reverseCharge,
  pricesIncludeTax: pricesIncludeTax,
  status: status,
  templateId: templateId,
  lines:
      lines ??
      const [
        DocumentLine(
          id: 'l1',
          description: 'Consulting',
          quantity: 2,
          ratePaise: 50000,
          discountBp: 1000,
          gstRateBp: 1800,
          hsnSac: '998311',
        ),
      ],
  createdAt: DateTime(2026),
);

PrintableDocument printable(Document d, [Business? b]) =>
    PrintableDocument.of(d, b ?? business);

void main() {
  group('title', () {
    test('a registered business issues a tax invoice', () {
      expect(printable(document()).title, 'Tax Invoice');
      expect(printable(document()).numberLabel, 'Invoice no.');
    });

    test(
      'a composition dealer issues a bill of supply with its declaration',
      () {
        final p = printable(
          document(),
          registered(GstRegistration.composition),
        );
        expect(p.title, 'Bill of Supply');
        expect(p.numberLabel, 'Bill no.');
        expect(p.showTax, isFalse);
        expect(p.declarations.single, contains('Composition taxable person'));
      },
    );

    test('an unregistered business issues a plain invoice', () {
      final p = printable(document(), registered(GstRegistration.unregistered));
      expect(p.title, 'Invoice');
      expect(p.declarations, isEmpty);
    });

    test('quotes and credit notes have their own titles', () {
      expect(printable(document(type: DocumentType.quote)).title, 'Quotation');
      expect(
        printable(document(type: DocumentType.creditNote)).title,
        'Credit Note',
      );
    });
  });

  test('facts include the place of supply and reverse charge', () {
    expect(printable(document(placeOfSupply: '27')).facts, [
      ('Invoice no.', 'INV/2026-27/0001'),
      ('Date', '21 Oct 2026'),
      ('Due date', '20 Nov 2026'),
      ('Place of supply', 'Maharashtra (27)'),
      ('Reverse charge', 'No'),
    ]);
  });

  test('quotes show validity and no reverse charge', () {
    final facts = printable(
      document(type: DocumentType.quote, number: 'QT/2026-27/0001'),
    ).facts;
    expect(facts.map((f) => f.$1), [
      'Quotation no.',
      'Date',
      'Valid until',
      'Place of supply',
    ]);
  });

  test('drafts print DRAFT and voided documents VOID', () {
    final draft = printable(
      document(status: DocumentStatus.draft, number: null),
    );
    expect(draft.number, 'Draft');
    expect(draft.watermark, 'DRAFT');
    expect(draft.fileName, 'Invoice-draft.pdf');
    expect(
      printable(document(status: DocumentStatus.voided)).watermark,
      'VOID',
    );
    expect(printable(document()).watermark, isNull);
  });

  test('file names replace the slashes of the number', () {
    expect(printable(document()).fileName, 'INV-2026-27-0001.pdf');
  });

  group('lines', () {
    test('show only the optional columns some line uses', () {
      final plain = printable(
        document(
          lines: const [
            DocumentLine(id: 'l1', description: 'Item', ratePaise: 100),
          ],
        ),
      );
      expect(plain.showHsn, isFalse);
      expect(plain.showDiscount, isFalse);

      final full = printable(document());
      expect(full.showHsn, isTrue);
      expect(full.showDiscount, isTrue);
    });

    test('print quantity, rate and taxable value', () {
      final line = printable(document()).lines.single;
      expect(line.quantity, '2 NOS');
      expect(line.rate, '500.00');
      expect(line.discount, '10%');
      expect(line.gstRate, '18%');
      expect(line.amount, '900.00');
    });

    test('with tax-inclusive rates the amount includes the tax', () {
      final p = printable(
        document(
          pricesIncludeTax: true,
          lines: const [
            DocumentLine(id: 'l1', description: 'Item', ratePaise: 11800),
          ],
        ),
      );
      expect(p.rateHeader, 'Rate incl. GST');
      expect(p.amountHeader, 'Amount incl. GST');
      expect(p.lines.single.amount, '118.00');
    });

    test('quantities drop trailing zeros', () {
      expect(formatQuantity(2), '2');
      expect(formatQuantity(2.5), '2.5');
      expect(formatQuantity(0.125), '0.125');
      expect(formatQuantity(1.10), '1.1');
    });
  });

  group('tax', () {
    test('intra-state splits each rate into CGST and SGST', () {
      final p = printable(document());
      final row = p.taxRows.single;
      expect((row.rate, row.halfRate), ('18%', '9%'));
      expect((row.taxable, row.cgst, row.sgst), ('900.00', '81.00', '81.00'));
      expect(p.totalRows.map((r) => (r.label, r.paise)), [
        ('Subtotal', 100000),
        ('Discount', -10000),
        ('Taxable value', 90000),
        ('CGST', 8100),
        ('SGST', 8100),
        ('Total', 106200),
      ]);
    });

    test('half of 0.25% is 0.125%', () {
      expect(halfRateLabel(25), '0.125%');
      expect(halfRateLabel(300), '1.5%');
      expect(halfRateLabel(4000), '20%');
    });

    test('union territories without a legislature charge UTGST', () {
      final chandigarh = Business.fromJson({
        ...business.toJson(),
        'stateCode': '04',
      });
      final p = printable(document(placeOfSupply: '04'), chandigarh);
      expect(p.totalRows.map((r) => r.label), contains('UTGST'));
    });

    test('inter-state charges IGST', () {
      final p = printable(document(placeOfSupply: '27'));
      expect(p.totalRows.map((r) => r.label), contains('IGST'));
      expect(p.taxRows.single.igst, '162.00');
    });

    test('tax-inclusive subtotals say they include GST', () {
      final p = printable(document(pricesIncludeTax: true));
      expect(p.totalRows.first.label, 'Subtotal incl. GST');
    });

    test('reverse charge states who pays the tax', () {
      final p = printable(document(reverseCharge: true));
      expect(p.facts.last, ('Reverse charge', 'Yes'));
      expect(p.declarations.single, contains('payable by the recipient'));
    });

    test('a bill of supply has no tax rows', () {
      final p = printable(document(), registered(GstRegistration.composition));
      expect(p.taxRows, isEmpty);
      expect(p.totalRows.map((r) => r.label), [
        'Subtotal',
        'Discount',
        'Amount',
        'Total',
      ]);
      expect(p.amountHeader, 'Amount');
    });
  });

  group('payment', () {
    test('invoices carry a UPI link for the balance due', () {
      // ₹1,062 total, ₹562 already paid.
      final p = PrintableDocument.of(document(), business, paidPaise: 56200);
      expect(
        p.upiLink,
        'upi://pay?pa=acme@okicici&pn=Acme&am=500.00&cu=INR'
        '&tn=INV%2F2026-27%2F0001',
      );
      expect(p.amountDue, '₹500.00');
      expect(p.totalRows.skip(5).map((r) => (r.label, r.paise, r.bold)), [
        ('Total', 106200, false),
        ('Paid', -56200, false),
        ('Balance due', 50000, true),
      ]);
      expect(p.watermark, isNull);
    });

    test('settled invoices print PAID and no QR code', () {
      final p = PrintableDocument.of(document(), business, paidPaise: 106200);
      expect(p.watermark, 'PAID');
      expect(p.upiLink, isNull);
      expect(p.totalRows.last.label, 'Balance due');
      expect(p.totalRows.last.paise, 0);
    });

    test('nothing to pay on quotes, voided or settled invoices', () {
      expect(printable(document(type: DocumentType.quote)).upiLink, isNull);
      expect(
        printable(document(status: DocumentStatus.voided)).upiLink,
        isNull,
      );
      expect(
        PrintableDocument.of(document(), business, paidPaise: 106200).upiLink,
        isNull,
      );
    });

    test('bank details print when there is an account number', () {
      expect(printable(document()).bankDetails, isEmpty);
      final withBank = Business.fromJson({
        ...business.toJson(),
        'bank': const BankDetails(
          accountName: 'Acme',
          accountNumber: '123456',
          ifsc: 'HDFC0001234',
          bankName: 'HDFC Bank',
          branch: 'MG Road',
        ).toJson(),
      });
      expect(printable(document(), withBank).bankDetails, [
        ('Account name', 'Acme'),
        ('Account no.', '123456'),
        ('IFSC', 'HDFC0001234'),
        ('Bank', 'HDFC Bank, MG Road'),
      ]);
    });
  });

  group('parties', () {
    test('the supplier shows its legal name under the trade name', () {
      final lines = printable(document()).supplierLines;
      expect(lines.first, 'Acme Traders Pvt Ltd');
      expect(lines, contains('GSTIN 29AABCA1234F1Z5'));
    });

    test('ship to appears only when it differs from bill to', () {
      expect(printable(document()).shipToLines, isNull);
      final shipping = printable(
        document(
          party: const Party(
            name: 'Globex',
            address: Address(city: 'Mysuru', stateCode: '29'),
            shippingAddress: Address(line1: 'Plot 4', city: 'Hassan'),
          ),
        ),
      );
      expect(shipping.shipToLines, ['Plot 4', 'Hassan']);
    });
  });

  test('the document template wins over the business default', () {
    expect(printable(document()).template, PdfTemplate.classic);
    expect(
      printable(document(templateId: 'modern')).template,
      PdfTemplate.modern,
    );
    expect(PdfTemplate.byId('unknown'), PdfTemplate.classic);
  });
}
