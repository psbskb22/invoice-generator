import '../../../core/format/amount_in_words.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../business/domain/business.dart';
import '../../documents/domain/document.dart';
import '../../documents/pdf/pdf_template.dart';
import '../domain/payment.dart';

/// What a payment receipt prints: who paid, how much, how, and for which
/// invoice.
class PrintableReceipt {
  const PrintableReceipt({
    required this.payment,
    required this.invoice,
    required this.business,
    required this.paidBeforePaise,
  });

  final Payment payment;
  final Document invoice;
  final Business business;

  /// Paid against the invoice before this payment.
  final int paidBeforePaise;

  String get title => 'Payment Receipt';

  String get number => payment.receiptNumber ?? 'Receipt';

  PdfTemplate get template => PdfTemplate.byId(business.templateId);

  String get amount => Money.format(payment.amountPaise);

  String get amountInWords => AmountInWords.rupees(payment.amountPaise);

  int get balanceAfterPaise {
    final left = invoice.totalPaise - paidBeforePaise - payment.amountPaise;
    return left > 0 ? left : 0;
  }

  List<(String, String)> get facts => [
    ('Receipt no.', number),
    ('Date', Dates.medium(payment.date)),
    ('Paid by', payment.method.label),
    if (payment.reference != null) ('Reference', payment.reference!),
  ];

  /// The invoice and where it stands after this payment.
  List<(String, String)> get invoiceRows => [
    ('Invoice no.', invoice.number ?? 'Draft'),
    ('Invoice date', Dates.medium(invoice.issueDate)),
    ('Invoice total', Money.format(invoice.totalPaise)),
    if (paidBeforePaise > 0) ('Paid earlier', Money.format(paidBeforePaise)),
    ('This payment', amount),
    ('Balance due', Money.format(balanceAfterPaise)),
  ];

  /// `RC-2026-27-0001.pdf`.
  String get fileName =>
      '${number.replaceAll(RegExp(r'[/\\:*?"<>|]'), '-')}.pdf';
}
