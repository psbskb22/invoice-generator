import '../../documents/domain/document.dart';
import '../../payments/domain/invoice_balance.dart';
import 'report_data.dart';

/// How long an unpaid balance has been overdue.
enum AgeBucket {
  notDue('Not yet due'),
  upTo30('1–30 days'),
  upTo60('31–60 days'),
  upTo90('61–90 days'),
  over90('Over 90 days');

  const AgeBucket(this.label);
  final String label;

  static AgeBucket of(int daysOverdue) => switch (daysOverdue) {
    <= 0 => notDue,
    <= 30 => upTo30,
    <= 60 => upTo60,
    <= 90 => upTo90,
    _ => over90,
  };
}

/// An invoice with money still owed on it.
class UnpaidInvoice {
  const UnpaidInvoice({
    required this.invoice,
    required this.balance,
    required this.daysOverdue,
  });

  final Document invoice;
  final InvoiceBalance balance;
  final int daysOverdue;

  AgeBucket get bucket => AgeBucket.of(daysOverdue);
}

/// What one customer owes, by age.
class AgeingRow {
  const AgeingRow({
    required this.customerId,
    required this.name,
    required this.amounts,
  });

  final String? customerId;
  final String name;
  final Map<AgeBucket, int> amounts;

  int get totalPaise => amounts.values.fold(0, (sum, paise) => sum + paise);
}

/// Receivables on [asOf]: every unpaid balance, grouped by customer and by
/// how far past due it is.
class AgeingReport {
  const AgeingReport({
    required this.asOf,
    required this.invoices,
    required this.rows,
  });

  factory AgeingReport.of(ReportData data, DateTime asOf) {
    final unpaid = <UnpaidInvoice>[];
    for (final taxed in data.invoices) {
      final balance = data.balanceOf(taxed.document);
      if (balance.isSettled) continue;
      unpaid.add(
        UnpaidInvoice(
          invoice: taxed.document,
          balance: balance,
          daysOverdue: balance.daysOverdue(asOf),
        ),
      );
    }
    unpaid.sort((a, b) => b.daysOverdue.compareTo(a.daysOverdue));

    final byCustomer = <String, AgeingRow>{};
    for (final entry in unpaid) {
      final party = entry.invoice.party;
      final key = entry.invoice.customerId ?? party?.name ?? '';
      final row = byCustomer[key] ??= AgeingRow(
        customerId: entry.invoice.customerId,
        name: party?.name ?? 'No customer',
        amounts: {for (final bucket in AgeBucket.values) bucket: 0},
      );
      row.amounts[entry.bucket] =
          row.amounts[entry.bucket]! + entry.balance.balancePaise;
    }
    final rows = byCustomer.values.toList()
      ..sort((a, b) => b.totalPaise.compareTo(a.totalPaise));
    return AgeingReport(asOf: asOf, invoices: unpaid, rows: rows);
  }

  final DateTime asOf;

  /// Most overdue first.
  final List<UnpaidInvoice> invoices;

  /// Customers owing most first.
  final List<AgeingRow> rows;

  int total(AgeBucket bucket) =>
      rows.fold(0, (sum, row) => sum + row.amounts[bucket]!);

  int get totalPaise => rows.fold(0, (sum, row) => sum + row.totalPaise);

  int get overduePaise => totalPaise - total(AgeBucket.notDue);

  List<UnpaidInvoice> get overdue => [
    for (final entry in invoices)
      if (entry.daysOverdue > 0) entry,
  ];
}
