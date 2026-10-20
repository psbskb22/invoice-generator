import 'package:intl/intl.dart';

import 'report_data.dart';
import 'report_period.dart';

/// Sales in a period: invoices, credit notes against them, the net, and
/// what was collected.
class SalesSummary {
  const SalesSummary({
    required this.period,
    required this.invoices,
    required this.creditNotes,
    required this.collectedPaise,
  });

  factory SalesSummary.of(ReportData data, ReportPeriod period) {
    var invoices = const TaxTotals();
    for (final invoice in data.invoicesIn(period)) {
      invoices += invoice.amounts;
    }
    var creditNotes = const TaxTotals();
    for (final note in data.creditNotesIn(period)) {
      creditNotes += note.amounts;
    }
    var collected = 0;
    for (final payment in data.payments) {
      if (period.contains(payment.date)) collected += payment.amountPaise;
    }
    return SalesSummary(
      period: period,
      invoices: invoices,
      creditNotes: creditNotes,
      collectedPaise: collected,
    );
  }

  final ReportPeriod period;
  final TaxTotals invoices;
  final TaxTotals creditNotes;
  final int collectedPaise;

  /// Invoices less credit notes.
  TaxTotals get net => invoices - creditNotes;
}

/// Net sales and collections for one month, for the dashboard chart.
class MonthlySales {
  const MonthlySales({
    required this.month,
    required this.salesPaise,
    required this.collectedPaise,
  });

  final ReportPeriod month;
  final int salesPaise;
  final int collectedPaise;

  /// `Apr`.
  String get shortLabel => DateFormat('MMM').format(month.from);

  static List<MonthlySales> over(ReportData data, ReportPeriod period) => [
    for (final month in period.months)
      () {
        final summary = SalesSummary.of(data, month);
        return MonthlySales(
          month: month,
          salesPaise: summary.net.total,
          collectedPaise: summary.collectedPaise,
        );
      }(),
  ];
}

/// A customer's net sales in a period.
class CustomerSales {
  const CustomerSales({
    required this.customerId,
    required this.name,
    required this.salesPaise,
    required this.invoiceCount,
  });

  final String? customerId;
  final String name;
  final int salesPaise;
  final int invoiceCount;

  /// Customers by net sales in [period], largest first.
  static List<CustomerSales> ranked(
    ReportData data,
    ReportPeriod period, {
    int? limit,
  }) {
    final totals =
        <String, ({String? id, String name, int sales, int count})>{};
    void add(TaxedDocument d, int sign, int count) {
      final party = d.document.party;
      final key = d.document.customerId ?? party?.name ?? '';
      final current = totals[key];
      totals[key] = (
        id: d.document.customerId,
        name: current?.name ?? party?.name ?? 'No customer',
        sales: (current?.sales ?? 0) + sign * d.totals.grandTotal,
        count: (current?.count ?? 0) + count,
      );
    }

    for (final invoice in data.invoicesIn(period)) {
      add(invoice, 1, 1);
    }
    for (final note in data.creditNotesIn(period)) {
      add(note, -1, 0);
    }
    final ranked = [
      for (final entry in totals.values)
        CustomerSales(
          customerId: entry.id,
          name: entry.name,
          salesPaise: entry.sales,
          invoiceCount: entry.count,
        ),
    ]..sort((a, b) => b.salesPaise.compareTo(a.salesPaise));
    return limit == null ? ranked : ranked.take(limit).toList();
  }
}
