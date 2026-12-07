import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../documents/domain/document.dart';
import '../../documents/presentation/pdf/pdf_dialog.dart';
import '../domain/payment.dart';
import '../pdf/printable_receipt.dart';
import '../pdf/receipt_pdf.dart';

/// Paid against the same invoice before [payment]: earlier dates, and
/// earlier receipts on the same date.
int paidBefore(Payment payment, Iterable<Payment> payments) {
  var paid = 0;
  for (final other in payments) {
    if (other.id == payment.id || other.documentId != payment.documentId) {
      continue;
    }
    final byDate = other.date.compareTo(payment.date);
    if (byDate < 0 ||
        (byDate == 0 && other.createdAt.isBefore(payment.createdAt))) {
      paid += other.amountPaise;
    }
  }
  return paid;
}

PrintableReceipt receiptFor(
  Payment payment,
  Document invoice,
  Iterable<Payment> payments,
) => PrintableReceipt(
  payment: payment,
  invoice: invoice,
  business: currentBusiness(),
  paidBeforePaise: paidBefore(payment, payments),
);

/// Shows the receipt for [payment] with print and share or save.
Future<void> showReceiptPdf(BuildContext context, PrintableReceipt receipt) =>
    showPdfDialog(
      context,
      title: 'Receipt ${receipt.number}',
      content: (receipt.payment, receipt.invoice, receipt.business),
      build: () => ReceiptPdf.build(receipt),
      fileName: receipt.fileName,
    );

IconData iconFor(PaymentMethod method) => switch (method) {
  PaymentMethod.upi => Icons.qr_code_2,
  PaymentMethod.bankTransfer => Icons.account_balance_outlined,
  PaymentMethod.cash => Icons.payments_outlined,
  PaymentMethod.card => Icons.credit_card,
  PaymentMethod.cheque => Icons.edit_note,
  PaymentMethod.other => Icons.more_horiz,
};
