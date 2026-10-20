import '../../../core/gst/indian_state.dart';
import 'ageing_report.dart';
import 'gst_report.dart';
import 'report_data.dart';
import 'report_table.dart';
import 'sales_report.dart';

/// Each report as the tables shown on screen and exported.
abstract final class ReportTables {
  static const _money = CellKind.money;

  /// `27-Maharashtra`, as the GST portal writes a place of supply.
  static String placeOfSupply(String? code) {
    final state = IndianState.byCode(code);
    return state == null ? (code ?? '') : '${state.code}-${state.name}';
  }

  static List<ReportTable> sales(
    SalesSummary summary,
    List<MonthlySales> months,
    List<CustomerSales> customers,
  ) {
    List<Object?> row(String label, TaxTotals t) => [
      label,
      t.count,
      t.taxable,
      t.cgst,
      t.sgst,
      t.igst,
      t.total,
    ];
    return [
      ReportTable(
        title: 'Sales summary',
        columns: const [
          ReportColumn(''),
          ReportColumn('Documents', CellKind.number),
          ReportColumn('Taxable value', _money),
          ReportColumn('CGST', _money),
          ReportColumn('SGST/UTGST', _money),
          ReportColumn('IGST', _money),
          ReportColumn('Total', _money),
        ],
        rows: [
          row('Invoices', summary.invoices),
          row('Credit notes', summary.creditNotes),
        ],
        totals: row('Net sales', summary.net),
        note:
            'Collected in the period: '
            '${ReportTable.display(summary.collectedPaise, _money)}',
      ),
      ReportTable(
        title: 'By month',
        columns: const [
          ReportColumn('Month'),
          ReportColumn('Net sales', _money),
          ReportColumn('Collected', _money),
        ],
        rows: [
          for (final month in months)
            [month.month.label, month.salesPaise, month.collectedPaise],
        ],
        totals: [
          'Total',
          months.fold<int>(0, (sum, m) => sum + m.salesPaise),
          months.fold<int>(0, (sum, m) => sum + m.collectedPaise),
        ],
      ),
      ReportTable(
        title: 'By customer',
        columns: const [
          ReportColumn('Customer'),
          ReportColumn('Invoices', CellKind.number),
          ReportColumn('Net sales', _money),
        ],
        rows: [
          for (final customer in customers)
            [customer.name, customer.invoiceCount, customer.salesPaise],
        ],
      ),
    ];
  }

  static List<ReportTable> ageing(AgeingReport report) => [
    ReportTable(
      title: 'Receivables',
      columns: [
        const ReportColumn('Customer'),
        for (final bucket in AgeBucket.values)
          ReportColumn(bucket.label, _money),
        const ReportColumn('Total', _money),
      ],
      rows: [
        for (final row in report.rows)
          [
            row.name,
            for (final bucket in AgeBucket.values) row.amounts[bucket],
            row.totalPaise,
          ],
      ],
      totals: [
        'Total',
        for (final bucket in AgeBucket.values) report.total(bucket),
        report.totalPaise,
      ],
    ),
    ReportTable(
      title: 'Unpaid invoices',
      columns: const [
        ReportColumn('Invoice'),
        ReportColumn('Customer'),
        ReportColumn('Date', CellKind.date),
        ReportColumn('Due date', CellKind.date),
        ReportColumn('Days overdue', CellKind.number),
        ReportColumn('Total', _money),
        ReportColumn('Balance due', _money),
      ],
      rows: [
        for (final entry in report.invoices)
          [
            entry.invoice.number,
            entry.invoice.party?.name,
            entry.invoice.issueDate,
            entry.invoice.dueDate,
            entry.daysOverdue,
            entry.balance.totalPaise,
            entry.balance.balancePaise,
          ],
      ],
    ),
  ];

  static List<ReportTable> gstr1(Gstr1 report) {
    const taxes = [
      ReportColumn('Taxable value', _money),
      ReportColumn('IGST', _money),
      ReportColumn('CGST', _money),
      ReportColumn('SGST/UTGST', _money),
    ];
    List<Object?> amounts(int taxable, int igst, int cgst, int sgst) => [
      taxable,
      igst,
      cgst,
      sgst,
    ];
    List<Object?> rateAmounts(RateLine line) => [
      line.rate.gstRateBp,
      ...amounts(
        line.rate.taxable,
        line.rate.igst,
        line.rate.cgst,
        line.rate.sgst,
      ),
    ];
    const hsnColumns = [
      ReportColumn('HSN/SAC'),
      ReportColumn('UQC'),
      ReportColumn('Total quantity', CellKind.number),
      ReportColumn('Rate', CellKind.rate),
      ReportColumn('Total value', _money),
      ...taxes,
    ];
    List<List<Object?>> hsnRows(List<HsnLine> lines) => [
      for (final line in lines)
        [
          line.hsnSac.isEmpty ? '(none)' : line.hsnSac,
          line.unit,
          line.quantity,
          line.rateBp,
          line.value,
          ...amounts(line.taxable, line.igst, line.cgst, line.sgst),
        ],
    ];

    return [
      ReportTable(
        title: 'B2B',
        columns: const [
          ReportColumn('GSTIN of recipient'),
          ReportColumn('Receiver name'),
          ReportColumn('Invoice number'),
          ReportColumn('Invoice date', CellKind.date),
          ReportColumn('Invoice value', _money),
          ReportColumn('Place of supply'),
          ReportColumn('Reverse charge'),
          ReportColumn('Rate', CellKind.rate),
          ...taxes,
        ],
        rows: [
          for (final line in report.b2b)
            [
              line.document.document.party?.gstin,
              line.document.document.party?.name,
              line.document.document.number,
              line.document.document.issueDate,
              line.document.totals.grandTotal,
              placeOfSupply(line.document.document.placeOfSupply),
              line.document.document.reverseCharge ? 'Y' : 'N',
              ...rateAmounts(line),
            ],
        ],
      ),
      ReportTable(
        title: 'B2CL',
        columns: const [
          ReportColumn('Invoice number'),
          ReportColumn('Invoice date', CellKind.date),
          ReportColumn('Invoice value', _money),
          ReportColumn('Place of supply'),
          ReportColumn('Rate', CellKind.rate),
          ReportColumn('Taxable value', _money),
          ReportColumn('IGST', _money),
        ],
        rows: [
          for (final line in report.b2cl)
            [
              line.document.document.number,
              line.document.document.issueDate,
              line.document.totals.grandTotal,
              placeOfSupply(line.document.document.placeOfSupply),
              line.rate.gstRateBp,
              line.rate.taxable,
              line.rate.igst,
            ],
        ],
        note: 'Inter-state invoices over ₹1,00,000 to unregistered buyers.',
      ),
      ReportTable(
        title: 'B2CS',
        columns: const [
          ReportColumn('Place of supply'),
          ReportColumn('Rate', CellKind.rate),
          ...taxes,
        ],
        rows: [
          for (final line in report.b2cs)
            [
              placeOfSupply(line.placeOfSupply),
              line.rateBp,
              ...amounts(line.taxable, line.igst, line.cgst, line.sgst),
            ],
        ],
        note: 'Net of credit notes on these sales.',
      ),
      ReportTable(
        title: 'CDNR',
        columns: const [
          ReportColumn('GSTIN of recipient'),
          ReportColumn('Receiver name'),
          ReportColumn('Note number'),
          ReportColumn('Note date', CellKind.date),
          ReportColumn('Against invoice'),
          ReportColumn('Invoice date', CellKind.date),
          ReportColumn('Note value', _money),
          ReportColumn('Place of supply'),
          ReportColumn('Rate', CellKind.rate),
          ...taxes,
        ],
        rows: [
          for (final line in report.cdnr)
            [
              line.document.document.party?.gstin,
              line.document.document.party?.name,
              line.document.document.number,
              line.document.document.issueDate,
              line.original?.number,
              line.original?.issueDate,
              line.document.totals.grandTotal,
              placeOfSupply(line.document.document.placeOfSupply),
              ...rateAmounts(line),
            ],
        ],
        note: 'Credit notes to registered customers.',
      ),
      ReportTable(
        title: 'CDNUR',
        columns: const [
          ReportColumn('Note number'),
          ReportColumn('Note date', CellKind.date),
          ReportColumn('Against invoice'),
          ReportColumn('Note value', _money),
          ReportColumn('Place of supply'),
          ReportColumn('Rate', CellKind.rate),
          ReportColumn('Taxable value', _money),
          ReportColumn('IGST', _money),
        ],
        rows: [
          for (final line in report.cdnur)
            [
              line.document.document.number,
              line.document.document.issueDate,
              line.original?.number,
              line.document.totals.grandTotal,
              placeOfSupply(line.document.document.placeOfSupply),
              line.rate.gstRateBp,
              line.rate.taxable,
              line.rate.igst,
            ],
        ],
        note: 'Credit notes on B2CL invoices.',
      ),
      ReportTable(
        title: 'HSN B2B',
        columns: hsnColumns,
        rows: hsnRows(report.hsnB2b),
        note: report.hasMissingHsn
            ? 'Some lines have no HSN/SAC code; GSTR-1 needs one.'
            : null,
      ),
      ReportTable(
        title: 'HSN B2C',
        columns: hsnColumns,
        rows: hsnRows(report.hsnB2c),
      ),
      ReportTable(
        title: 'Documents issued',
        columns: const [
          ReportColumn('Nature of document'),
          ReportColumn('From'),
          ReportColumn('To'),
          ReportColumn('Total number', CellKind.number),
          ReportColumn('Cancelled', CellKind.number),
        ],
        rows: [
          for (final line in report.series)
            [line.label, line.from, line.to, line.total, line.cancelled],
        ],
      ),
    ];
  }

  static List<ReportTable> gstr3b(Gstr3b report) => [
    ReportTable(
      title: 'Outward supplies',
      columns: const [
        ReportColumn('Nature of supplies'),
        ReportColumn('Taxable value', _money),
        ReportColumn('IGST', _money),
        ReportColumn('CGST', _money),
        ReportColumn('SGST/UTGST', _money),
      ],
      rows: [
        [
          '3.1(a) Taxable outward supplies',
          report.taxable,
          report.igst,
          report.cgst,
          report.sgst,
        ],
        ['3.1(c) Nil rated', report.nilRatedTaxable, null, null, null],
        [
          'Supplies on which the recipient pays tax (reverse charge)',
          report.reverseChargeTaxable,
          null,
          null,
          null,
        ],
      ],
      note:
          'Net of credit notes. Input tax credit (table 4) is not tracked '
          'here; check with your accountant before filing.',
    ),
    ReportTable(
      title: 'Inter-state to unregistered',
      columns: const [
        ReportColumn('Place of supply'),
        ReportColumn('Taxable value', _money),
        ReportColumn('IGST', _money),
      ],
      rows: [
        for (final line in report.interStateUnregistered)
          [placeOfSupply(line.placeOfSupply), line.taxable, line.igst],
      ],
      note: 'Table 3.2.',
    ),
  ];
}
