import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';
import 'package:invoice_generator/features/reports/domain/ageing_report.dart';
import 'package:invoice_generator/features/reports/domain/gst_report.dart';
import 'package:invoice_generator/features/reports/domain/report_data.dart';
import 'package:invoice_generator/features/reports/domain/report_period.dart';
import 'package:invoice_generator/features/reports/domain/report_table.dart';
import 'package:invoice_generator/features/reports/domain/report_tables.dart';
import 'package:invoice_generator/features/reports/domain/sales_report.dart';

final business = Business(
  id: 'b1',
  ownerUid: 'u1',
  legalName: 'Acme Traders',
  gstin: '29AABCA1234F1Z5',
  stateCode: '29',
  createdAt: DateTime(2026),
);

var _number = 0;

Document doc(
  String id, {
  DocumentType type = DocumentType.invoice,
  DocumentStatus status = DocumentStatus.issued,
  String? gstin,
  required String state,
  required List<(int, int, String)> lines,
  DateTime? on,
  DateTime? due,
  bool reverseCharge = false,
  String? against,
}) {
  final prefix = type == DocumentType.creditNote ? 'CN' : 'INV';
  final document = Document(
    id: id,
    type: type,
    status: status,
    number: status == DocumentStatus.draft
        ? null
        : '$prefix/2026-27/${(++_number).toString().padLeft(4, '0')}',
    financialYear: '2026-27',
    // A credit note is for the customer of its invoice.
    customerId: 'c-${against ?? id}',
    party: Party(
      name: 'Customer ${against ?? id}',
      gstin: gstin,
      address: Address(stateCode: state),
    ),
    placeOfSupply: state,
    reverseCharge: reverseCharge,
    issueDate: on ?? DateTime.utc(2026, 10, 5),
    dueDate: due ?? DateTime.utc(2026, 10, 20),
    relatedId: against,
    lines: [
      for (var i = 0; i < lines.length; i++)
        DocumentLine(
          id: '$id-$i',
          description: 'Line $i',
          ratePaise: lines[i].$1,
          gstRateBp: lines[i].$2,
          hsnSac: lines[i].$3,
        ),
    ],
    createdAt: DateTime(2026),
  );
  return DocumentRepository.withTotals(document, business);
}

void main() {
  final october = ReportPeriod.month(2026, 10);
  late List<Document> documents;
  late ReportData data;

  setUp(() {
    _number = 0;
    documents = [
      // B2B within Karnataka: ₹1,000 + 9% + 9% = ₹1,180.
      doc(
        'b2b-intra',
        gstin: '29AAPFU0939F1ZV',
        state: '29',
        lines: [(100000, 1800, '998311')],
      ),
      // B2B to Maharashtra at two rates: ₹2,500 + ₹385 IGST.
      doc(
        'b2b-inter',
        gstin: '27AAPFU0939F1ZV',
        state: '27',
        lines: [(200000, 1800, '8471'), (50000, 500, '4901')],
      ),
      // Small B2C sale in Karnataka: ₹300 + 5%, and a nil-rated ₹400.
      doc(
        'b2c-small',
        state: '29',
        lines: [(30000, 500, '4901'), (40000, 0, '0401')],
      ),
      // Unregistered buyer in Maharashtra over ₹1 lakh: B2CL.
      doc('b2cl', state: '27', lines: [(15000000, 1800, '8471')]),
      // Unregistered buyer in Tamil Nadu under ₹1 lakh: B2CS with IGST.
      doc('b2cs-inter', state: '33', lines: [(1000000, 1800, '8471')]),
      // Reverse charge: the recipient pays the ₹180.
      doc(
        'rcm',
        gstin: '29AAPFU0939F1ZV',
        state: '29',
        reverseCharge: true,
        lines: [(100000, 1800, '9965')],
      ),
      doc(
        'voided',
        status: DocumentStatus.voided,
        state: '29',
        lines: [(500000, 1800, '8471')],
      ),
      doc(
        'draft',
        status: DocumentStatus.draft,
        state: '29',
        lines: [(500000, 1800, '8471')],
      ),
      // Last month: outside October.
      doc(
        'september',
        state: '29',
        on: DateTime.utc(2026, 9, 10),
        due: DateTime.utc(2026, 9, 25),
        lines: [(10000, 1800, '8471')],
      ),
      // ₹200 + 18% back on the first invoice: CDNR.
      doc(
        'cn-b2b',
        type: DocumentType.creditNote,
        gstin: '29AAPFU0939F1ZV',
        state: '29',
        against: 'b2b-intra',
        on: DateTime.utc(2026, 10, 15),
        lines: [(20000, 1800, '998311')],
      ),
      // ₹100 + 5% back on the small B2C sale: netted in B2CS.
      doc(
        'cn-b2c',
        type: DocumentType.creditNote,
        state: '29',
        against: 'b2c-small',
        on: DateTime.utc(2026, 10, 16),
        lines: [(10000, 500, '4901')],
      ),
    ];
    data = ReportData(
      business: business,
      documents: documents,
      payments: [
        Payment(
          id: 'p1',
          documentId: 'b2b-intra',
          date: DateTime.utc(2026, 10, 10),
          amountPaise: 50000,
          createdAt: DateTime(2026),
        ),
        Payment(
          id: 'p2',
          documentId: 'september',
          date: DateTime.utc(2026, 9, 30),
          amountPaise: 11800,
          createdAt: DateTime(2026),
        ),
      ],
    );
  });

  Document byId(String id) => documents.firstWhere((d) => d.id == id);

  int sumOf(Iterable<String> ids, int Function(Document d) value) =>
      ids.fold(0, (sum, id) => sum + value(byId(id)));

  const octoberInvoices = [
    'b2b-intra',
    'b2b-inter',
    'b2c-small',
    'b2cl',
    'b2cs-inter',
    'rcm',
  ];

  group('sales', () {
    test('count issued invoices in the period, net of credit notes', () {
      final summary = SalesSummary.of(data, october);

      expect(summary.invoices.count, 6);
      expect(
        summary.invoices.total,
        sumOf(octoberInvoices, (d) => d.totalPaise),
      );
      expect(summary.creditNotes.count, 2);
      expect(summary.creditNotes.total, 23600 + 10500);
      expect(summary.net.total, summary.invoices.total - 34100);
      expect(summary.net.taxable, summary.invoices.taxable - 30000);
      expect(summary.collectedPaise, 50000);
    });

    test('months add up to the year', () {
      final year = ReportPeriod.financialYear('2026-27');
      final months = MonthlySales.over(data, year);
      expect(months, hasLength(12));
      expect(months.first.shortLabel, 'Apr');
      expect(
        months.fold(0, (sum, m) => sum + m.salesPaise),
        SalesSummary.of(data, year).net.total,
      );
      expect(months[5].collectedPaise, 11800); // September
    });

    test('rank customers by net sales', () {
      final ranked = CustomerSales.ranked(data, october, limit: 2);
      expect(ranked.first.name, 'Customer b2cl');
      expect(ranked.first.salesPaise, byId('b2cl').totalPaise);
      expect(ranked, hasLength(2));
      final first = CustomerSales.ranked(
        data,
        october,
      ).firstWhere((c) => c.name == 'Customer b2b-intra');
      expect(first.salesPaise, 118000 - 23600);
    });
  });

  group('GSTR-1', () {
    late Gstr1 gstr1;
    setUp(() => gstr1 = Gstr1.of(data, october));

    test('sorts supplies into B2B, B2CL and B2CS', () {
      expect(gstr1.b2b.map((l) => (l.document.document.id, l.rate.gstRateBp)), [
        ('b2b-intra', 1800),
        ('b2b-inter', 500),
        ('b2b-inter', 1800),
        ('rcm', 1800),
      ]);
      expect(gstr1.b2cl.single.document.document.id, 'b2cl');
      expect(gstr1.b2cl.single.rate.igst, 2700000);
      expect(
        gstr1.b2cs.map((l) => (l.placeOfSupply, l.rateBp, l.taxable, l.igst)),
        [
          ('29', 0, 40000, 0),
          ('29', 500, 30000 - 10000, 0),
          ('33', 1800, 1000000, 180000),
        ],
      );
    });

    test('lists credit notes to registered customers with their invoice', () {
      final line = gstr1.cdnr.single;
      expect(line.document.document.id, 'cn-b2b');
      expect(line.original!.number, byId('b2b-intra').number);
      expect((line.rate.cgst, line.rate.sgst), (1800, 1800));
      expect(gstr1.cdnur, isEmpty);
    });

    test('the HSN summary reconciles with net taxable value and tax', () {
      final net = SalesSummary.of(data, october).net;
      final lines = [...gstr1.hsnB2b, ...gstr1.hsnB2c];
      expect(lines.fold(0, (s, l) => s + l.taxable), net.taxable);
      expect(lines.fold(0, (s, l) => s + l.cgst + l.sgst + l.igst), net.tax);
      final it = gstr1.hsnB2c.firstWhere((l) => l.hsnSac == '8471');
      expect(it.quantity, 2);
      expect(it.taxable, 15000000 + 1000000);
      expect(gstr1.hasMissingHsn, isFalse);
    });

    test('counts the numbers used, voided ones included', () {
      final invoices = gstr1.series.first;
      expect(invoices.from, 'INV/2026-27/0001');
      expect(invoices.to, 'INV/2026-27/0007');
      expect(invoices.total, 7);
      expect(invoices.cancelled, 1);
      expect(gstr1.series.last.label, 'Credit notes');
      expect(gstr1.series.last.total, 2);
    });
  });

  test('GSTR-3B separates nil-rated and reverse charge supplies', () {
    final gstr3b = Gstr3b.of(data, october);
    final net = SalesSummary.of(data, october).net;
    final rcm = byId('rcm');

    expect(gstr3b.nilRatedTaxable, 40000);
    expect(gstr3b.reverseChargeTaxable, 100000);
    expect(gstr3b.taxable, net.taxable - 40000 - 100000);
    // The recipient pays reverse-charge tax, so it is not the supplier's.
    expect(
      gstr3b.tax,
      net.tax - DocumentRepository.totalsFor(rcm, business).tax,
    );
    expect(
      gstr3b.interStateUnregistered.map((l) => (l.placeOfSupply, l.taxable)),
      [('27', 15000000), ('33', 1000000)],
    );
  });

  group('ageing', () {
    test('balances after payments and credit notes, by days overdue', () {
      final report = AgeingReport.of(data, DateTime(2026, 11, 25));
      final first = report.invoices.firstWhere(
        (u) => u.invoice.id == 'b2b-intra',
      );
      expect(first.balance.balancePaise, 118000 - 50000 - 23600);
      expect(first.daysOverdue, 36);
      expect(first.bucket, AgeBucket.upTo60);

      // Paid in full in September: not owed.
      expect(report.invoices.any((u) => u.invoice.id == 'september'), isFalse);
      expect(report.invoices.any((u) => u.invoice.id == 'voided'), isFalse);

      final owed = report.invoices.fold(
        0,
        (sum, u) => sum + u.balance.balancePaise,
      );
      expect(report.totalPaise, owed);
      expect(report.total(AgeBucket.notDue), 0);
      expect(report.overduePaise, owed);
    });

    test('nothing is overdue before the due date', () {
      final report = AgeingReport.of(data, DateTime(2026, 10, 18));
      expect(report.overduePaise, 0);
      expect(report.total(AgeBucket.notDue), report.totalPaise);
    });
  });

  group('tables', () {
    test('CSV escapes cells and writes plain rupees', () {
      final table = ReportTable(
        title: 'Test',
        columns: const [
          ReportColumn('Name'),
          ReportColumn('Amount', CellKind.money),
          ReportColumn('Rate', CellKind.rate),
          ReportColumn('Date', CellKind.date),
        ],
        rows: [
          ['Rao, "Sons"', 123456, 25, DateTime.utc(2026, 10, 5)],
          ['Plain', -50, 1800, null],
        ],
        totals: ['Total', 123406, null, null],
      );
      expect(
        table.toCsv(),
        '﻿Name,Amount,Rate,Date\r\n'
        '"Rao, ""Sons""",1234.56,0.25,2026-10-05\r\n'
        'Plain,-0.50,18,\r\n'
        'Total,1234.06,,\r\n',
      );
      expect(ReportTable.display(123456, CellKind.money), '1,234.56');
      expect(ReportTable.display(25, CellKind.rate), '0.25%');
    });

    test('every report exports to one Excel workbook', () {
      final tables = [
        ...ReportTables.sales(
          SalesSummary.of(data, october),
          MonthlySales.over(data, october),
          CustomerSales.ranked(data, october),
        ),
        ...ReportTables.ageing(AgeingReport.of(data, DateTime(2026, 11, 1))),
        ...ReportTables.gstr1(Gstr1.of(data, october)),
        ...ReportTables.gstr3b(Gstr3b.of(data, october)),
      ];
      for (final table in tables) {
        for (final row in table.rows) {
          expect(row, hasLength(table.columns.length), reason: table.title);
        }
      }
      final bytes = ReportTable.toXlsx(tables);
      // An .xlsx is a zip archive.
      expect(ascii.decode(bytes.sublist(0, 2)), 'PK');
    });

    test('places of supply read like the GST portal', () {
      expect(ReportTables.placeOfSupply('27'), '27-Maharashtra');
    });
  });
}
