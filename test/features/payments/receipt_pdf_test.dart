import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';
import 'package:invoice_generator/features/payments/pdf/printable_receipt.dart';
import 'package:invoice_generator/features/payments/pdf/receipt_pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final receipt = PrintableReceipt(
    payment: Payment(
      id: 'p2',
      documentId: 'inv1',
      date: DateTime.utc(2026, 10, 25),
      amountPaise: 50000,
      method: PaymentMethod.upi,
      reference: '429911223344',
      receiptNumber: 'RC/2026-27/0007',
      createdAt: DateTime(2026, 10, 25),
    ),
    invoice: Document(
      id: 'inv1',
      type: DocumentType.invoice,
      number: 'INV/2026-27/0001',
      status: DocumentStatus.issued,
      party: const Party(name: 'Globex'),
      issueDate: DateTime.utc(2026, 10, 1),
      totalPaise: 118000,
      createdAt: DateTime(2026),
    ),
    business: Business(
      id: 'b1',
      ownerUid: 'u1',
      legalName: 'Acme Traders',
      stateCode: '29',
      createdAt: DateTime(2026),
    ),
    paidBeforePaise: 18000,
  );

  test('a receipt shows the payment and what is left on the invoice', () {
    expect(receipt.amount, '₹500.00');
    expect(receipt.amountInWords, 'Rupees Five Hundred Only');
    expect(receipt.facts, [
      ('Receipt no.', 'RC/2026-27/0007'),
      ('Date', '25 Oct 2026'),
      ('Paid by', 'UPI'),
      ('Reference', '429911223344'),
    ]);
    expect(receipt.invoiceRows, [
      ('Invoice no.', 'INV/2026-27/0001'),
      ('Invoice date', '1 Oct 2026'),
      ('Invoice total', '₹1,180.00'),
      ('Paid earlier', '₹180.00'),
      ('This payment', '₹500.00'),
      ('Balance due', '₹500.00'),
    ]);
    expect(receipt.fileName, 'RC-2026-27-0007.pdf');
  });

  test('builds a one-page PDF', () async {
    final pdf = await ReceiptPdf.document(receipt);
    final bytes = await pdf.save();
    expect(ascii.decode(bytes.sublist(0, 5)), '%PDF-');
    expect(pdf.document.pdfPageList.pages.length, 1);
  });
}
