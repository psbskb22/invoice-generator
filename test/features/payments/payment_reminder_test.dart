import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/domain/invoice_balance.dart';
import 'package:invoice_generator/features/payments/domain/payment_reminder.dart';

void main() {
  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders Pvt Ltd',
    tradeName: 'Acme',
    stateCode: '29',
    upiId: 'acme@okicici',
    phone: '+91 98450 12345',
    bank: const BankDetails(
      accountName: 'Acme Traders',
      accountNumber: '123456',
      ifsc: 'HDFC0001234',
    ),
    createdAt: DateTime(2026),
  );
  final invoice = Document(
    id: 'inv1',
    type: DocumentType.invoice,
    number: 'INV/2026-27/0001',
    status: DocumentStatus.issued,
    party: const Party(name: 'Globex'),
    issueDate: DateTime.utc(2026, 10, 1),
    dueDate: DateTime.utc(2026, 10, 31),
    totalPaise: 118000,
    createdAt: DateTime(2026),
  );

  PaymentReminder reminder({int paid = 0, required DateTime today}) =>
      PaymentReminder(
        invoice: invoice,
        business: business,
        balance: InvoiceBalance.of(invoice, paidPaise: paid),
        today: today,
      );

  test('an overdue reminder says how late and how much', () {
    final message = reminder(today: DateTime(2026, 11, 5)).message;
    expect(
      message,
      'Hello Globex,\n'
      '\n'
      'This is a reminder that invoice INV/2026-27/0001 dated 1 Oct 2026 '
      'was due on 31 Oct 2026 and is now 5 days overdue.\n'
      'Amount due: ₹1,180.00.\n'
      'Pay by UPI: acme@okicici\n'
      'Bank transfer: Acme Traders, A/c 123456, IFSC HDFC0001234\n'
      '\n'
      'Please ignore this if you have already paid.\n'
      'Thank you,\n'
      'Acme\n'
      '+91 98450 12345',
    );
  });

  test('before the due date it is a friendly reminder of the balance', () {
    final lines = reminder(paid: 18000, today: DateTime(2026, 10, 20)).lines;
    expect(
      lines[2],
      'This is a friendly reminder that invoice INV/2026-27/0001 dated '
      '1 Oct 2026 is due on 31 Oct 2026.',
    );
    expect(lines[3], 'Balance due: ₹1,000.00 (of ₹1,180.00).');
  });

  test('WhatsApp links carry the number and the encoded message', () {
    final uri = reminder(today: DateTime(2026, 11, 5)).whatsApp('98200 12345');
    expect(uri.scheme, 'https');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/919820012345');
    expect(uri.queryParameters['text'], startsWith('Hello Globex,\n'));
    expect(uri.toString(), isNot(contains('+')));
  });

  test('without a phone number WhatsApp asks whom to send to', () {
    final uri = reminder(today: DateTime(2026, 11, 5)).whatsApp(null);
    expect(uri.path, '/');
  });

  test('email links fill the subject and body', () {
    final uri = reminder(today: DateTime(2026, 11, 5)).email('ap@globex.in');
    expect(uri.scheme, 'mailto');
    expect(uri.path, 'ap@globex.in');
    expect(
      uri.queryParameters['subject'],
      'Payment reminder: invoice INV/2026-27/0001 from Acme',
    );
    expect(uri.queryParameters['body'], contains('\r\nAmount due: ₹1,180.00.'));
  });

  test('normalises Indian phone numbers for WhatsApp', () {
    expect(PaymentReminder.whatsAppNumber('9845012345'), '919845012345');
    expect(PaymentReminder.whatsAppNumber('+91 98450-12345'), '919845012345');
    expect(PaymentReminder.whatsAppNumber('098450 12345'), '919845012345');
    expect(PaymentReminder.whatsAppNumber('0044 20 7946 0958'), '442079460958');
    expect(PaymentReminder.whatsAppNumber('12345'), isNull);
    expect(PaymentReminder.whatsAppNumber(null), isNull);
  });
}
