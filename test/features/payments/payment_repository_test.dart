import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/data/payment_repository.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';
import 'package:invoice_generator/features/payments/presentation/receipt_actions.dart';

void main() {
  late AppDatabase db;
  late PaymentRepository payments;
  var today = DateTime(2026, 10, 21, 10);
  var ids = 0;

  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders',
    stateCode: '29',
    createdAt: DateTime(2026),
  );
  final invoice = Document(
    id: 'inv1',
    type: DocumentType.invoice,
    number: 'INV/2026-27/0001',
    status: DocumentStatus.issued,
    customerId: 'c1',
    issueDate: DateTime.utc(2026, 10, 1),
    dueDate: DateTime.utc(2026, 10, 31),
    totalPaise: 100000,
    createdAt: DateTime(2026, 10, 1),
  );

  setUp(() async {
    db = await AppDatabase.inMemory();
    today = DateTime(2026, 10, 21, 10);
    ids = 0;
    payments = PaymentRepository(
      Stores(db).payments,
      clock: () => today,
      newId: () => 'p${ids++}',
    );
  });

  tearDown(() => db.close());

  Future<Payment> pay(
    int paise, {
    Document? against,
    DateTime? on,
    String? reference,
  }) async {
    final draft = await payments.newPayment(against ?? invoice);
    return payments.record(
      Payment(
        id: draft.id,
        documentId: draft.documentId,
        date: on ?? draft.date,
        amountPaise: paise,
        method: PaymentMethod.bankTransfer,
        reference: reference,
        createdAt: today,
      ),
      against ?? invoice,
      business,
    );
  }

  test('a new payment is for the whole balance, dated today', () async {
    final draft = await payments.newPayment(invoice);
    expect(draft.amountPaise, 100000);
    expect(draft.date, DateTime.utc(2026, 10, 21));
    expect(draft.customerId, 'c1');
  });

  test('payments are numbered as receipts and reduce the balance', () async {
    final first = await pay(40000, reference: '  UTR123  ');
    today = today.add(const Duration(hours: 1));
    final second = await pay(60000);

    expect(first.receiptNumber, 'RC/2026-27/0001');
    expect(first.reference, 'UTR123');
    expect(second.receiptNumber, 'RC/2026-27/0002');
    expect(first.customerId, 'c1');

    final balance = await payments.balanceOf(invoice);
    expect(balance.paidPaise, 100000);
    expect(balance.isSettled, isTrue);
    expect((await payments.list(documentId: invoice.id)).map((p) => p.id), [
      second.id,
      first.id,
    ]);
  });

  test('receipt numbers restart each financial year', () async {
    await pay(10000);
    final next = await pay(10000, on: DateTime.utc(2027, 4, 1));
    expect(next.receiptNumber, 'RC/2027-28/0001');
  });

  test('rejects nothing, too much, and invoices not issued', () async {
    await expectLater(pay(0), throwsA(isA<PaymentRejected>()));
    await expectLater(
      pay(100001),
      throwsA(
        isA<PaymentRejected>().having(
          (e) => e.message,
          'message',
          contains('₹1,000.00'),
        ),
      ),
    );
    await pay(70000);
    await expectLater(pay(30001), throwsA(isA<PaymentRejected>()));

    final draft = Document(
      id: 'd2',
      type: DocumentType.invoice,
      issueDate: DateTime.utc(2026, 10, 1),
      totalPaise: 5000,
      createdAt: DateTime(2026),
    );
    await expectLater(
      pay(100, against: draft),
      throwsA(isA<PaymentRejected>()),
    );
  });

  test('totals payments per invoice', () async {
    final other = Document(
      id: 'inv2',
      type: DocumentType.invoice,
      status: DocumentStatus.issued,
      issueDate: DateTime.utc(2026, 10, 2),
      totalPaise: 50000,
      createdAt: DateTime(2026),
    );
    await pay(25000);
    await pay(15000);
    await pay(50000, against: other);

    expect(await payments.paidByDocument(), {'inv1': 40000, 'inv2': 50000});
  });

  test('removing a payment makes it due again', () async {
    final payment = await pay(40000);
    await payments.delete(payment);
    expect((await payments.balanceOf(invoice)).balancePaise, 100000);
  });

  test('a receipt knows what was paid before it', () async {
    final first = await pay(30000);
    today = today.add(const Duration(minutes: 5));
    final second = await pay(20000);
    final all = await payments.list(documentId: invoice.id);

    expect(paidBefore(first, all), 0);
    expect(paidBefore(second, all), 30000);
  });
}
