import '../../../core/data/json.dart';
import '../../documents/domain/document.dart';

/// Where an issued invoice stands with its payments.
enum PaymentState {
  unpaid('Unpaid'),
  partlyPaid('Partly paid'),
  paid('Paid'),

  /// Settled by credit notes, with nothing paid.
  credited('Credited'),
  overdue('Overdue');

  const PaymentState(this.label);
  final String label;

  /// Nothing left to pay.
  bool get isSettled => this == paid || this == credited;
}

/// An invoice's total, what has been paid and credited against it, and
/// what is left.
///
/// Worked out from the payments and credit notes each time rather than
/// stored on the invoice, so payments recorded on two devices offline both
/// count.
class InvoiceBalance {
  const InvoiceBalance({
    required this.totalPaise,
    required this.paidPaise,
    this.creditedPaise = 0,
    this.dueDate,
  });

  factory InvoiceBalance.of(
    Document invoice, {
    required int paidPaise,
    int creditedPaise = 0,
  }) => InvoiceBalance(
    totalPaise: invoice.totalPaise,
    paidPaise: paidPaise,
    creditedPaise: creditedPaise,
    dueDate: invoice.dueDate,
  );

  final int totalPaise;
  final int paidPaise;

  /// Issued credit notes against the invoice.
  final int creditedPaise;
  final DateTime? dueDate;

  /// What is still to pay; never below zero.
  int get balancePaise {
    final left = totalPaise - paidPaise - creditedPaise;
    return left > 0 ? left : 0;
  }

  bool get isSettled => balancePaise == 0;

  /// Whole days past the due date on [today]; 0 when not overdue.
  int daysOverdue(DateTime today) {
    final due = dueDate;
    if (due == null || isSettled) return 0;
    final days = Json.dateOnly(today).difference(Json.dateOnly(due)).inDays;
    return days > 0 ? days : 0;
  }

  PaymentState state(DateTime today) {
    if (isSettled) {
      return paidPaise == 0 && creditedPaise > 0
          ? PaymentState.credited
          : PaymentState.paid;
    }
    if (daysOverdue(today) > 0) return PaymentState.overdue;
    return paidPaise > 0 ? PaymentState.partlyPaid : PaymentState.unpaid;
  }

  /// Payment state applies only to issued invoices: not drafts, voided
  /// invoices, quotes or credit notes.
  static bool tracks(Document document) =>
      document.type == DocumentType.invoice &&
      document.status == DocumentStatus.issued;
}
