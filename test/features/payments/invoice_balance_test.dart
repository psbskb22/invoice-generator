import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/domain/invoice_balance.dart';

void main() {
  final due = DateTime.utc(2026, 11, 20);
  InvoiceBalance balance(int paid, {DateTime? dueDate}) => InvoiceBalance(
    totalPaise: 100000,
    paidPaise: paid,
    dueDate: dueDate ?? due,
  );

  test('unpaid, partly paid and paid before the due date', () {
    final today = DateTime(2026, 11, 1);
    expect(balance(0).state(today), PaymentState.unpaid);
    expect(balance(40000).state(today), PaymentState.partlyPaid);
    expect(balance(40000).balancePaise, 60000);
    expect(balance(100000).state(today), PaymentState.paid);
  });

  test('overdue from the day after the due date until paid', () {
    expect(balance(0).state(DateTime(2026, 11, 20, 23)), PaymentState.unpaid);
    expect(balance(0).daysOverdue(DateTime(2026, 11, 20)), 0);

    final later = DateTime(2026, 11, 25, 9);
    expect(balance(40000).state(later), PaymentState.overdue);
    expect(balance(40000).daysOverdue(later), 5);
    expect(balance(100000).state(later), PaymentState.paid);
    expect(balance(100000).daysOverdue(later), 0);
  });

  test('without a due date an invoice is never overdue', () {
    final open = InvoiceBalance(totalPaise: 100000, paidPaise: 0);
    expect(open.state(DateTime(2030)), PaymentState.unpaid);
  });

  test('overpaying never shows a negative balance', () {
    expect(balance(120000).balancePaise, 0);
    expect(balance(120000).isSettled, isTrue);
  });

  test('only issued invoices track payments', () {
    Document doc(DocumentType type, DocumentStatus status) => Document(
      id: 'd',
      type: type,
      status: status,
      issueDate: DateTime.utc(2026),
      createdAt: DateTime(2026),
    );
    expect(
      InvoiceBalance.tracks(doc(DocumentType.invoice, DocumentStatus.issued)),
      isTrue,
    );
    expect(
      InvoiceBalance.tracks(doc(DocumentType.invoice, DocumentStatus.draft)),
      isFalse,
    );
    expect(
      InvoiceBalance.tracks(doc(DocumentType.invoice, DocumentStatus.voided)),
      isFalse,
    );
    expect(
      InvoiceBalance.tracks(doc(DocumentType.quote, DocumentStatus.issued)),
      isFalse,
    );
  });
}
