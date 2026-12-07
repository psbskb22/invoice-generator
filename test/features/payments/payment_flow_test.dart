import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/data/payment_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  final globex = Customer(
    id: 'c1',
    name: 'Globex Industries',
    phone: '98200 12345',
    billingAddress: const Address(city: 'Pune', stateCode: '27'),
    createdAt: DateTime(2026),
  );

  /// ₹1,000 plus 18% IGST: ₹1,180.
  Future<Document> issueInvoice(
    WidgetTester tester,
    AppHarness app, {
    DateTime? on,
    DateTime? due,
  }) async {
    final issued = await tester.runAsync(() {
      final documents = app.get<DocumentRepository>();
      final draft = documents.newDraft(
        DocumentType.invoice,
        testBusiness,
        customer: globex,
      );
      return documents.issue(
        draft.copyWith(
          issueDate: on,
          dueDate: due,
          lines: const [
            DocumentLine(
              id: 'l1',
              description: 'Consulting',
              ratePaise: 100000,
            ),
          ],
        ),
        testBusiness,
      );
    });
    return issued!;
  }

  Future<void> recordPayment(
    WidgetTester tester,
    AppHarness app, {
    String? amount,
  }) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Record payment'));
    await app.settle();
    if (amount != null) {
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount received'),
        amount,
      );
    }
    await tester.tap(find.widgetWithText(FilledButton, 'Record'));
    await app.settle();
  }

  testWidgets('part and then full payment settle an invoice', (tester) async {
    final app = await AppHarness.start(tester);
    final invoice = await issueInvoice(tester, app);
    await app.go('/invoices/${invoice.id}');
    expect(find.text('Unpaid'), findsWidgets);
    expect(find.text('₹1,180.00'), findsWidgets);

    await recordPayment(tester, app, amount: '500');
    expect(find.textContaining('recorded as RC/'), findsOneWidget);
    expect(find.text('Partly paid'), findsWidgets);
    expect(find.text('₹680.00'), findsWidgets);

    // The dialog offers what is left.
    await recordPayment(tester, app);
    expect(find.text('Paid'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Record payment'), findsNothing);

    final payments = await tester.runAsync(
      () => app.get<PaymentRepository>().list(documentId: invoice.id),
    );
    expect(payments!.map((p) => p.amountPaise), [68000, 50000]);
    expect(payments.map((p) => p.receiptNumber!.endsWith('0002')), [
      true,
      false,
    ]);

    await app.go('/payments');
    expect(find.text('Globex Industries'), findsNWidgets(2));
    await tester.tap(find.text('₹500.00'));
    await app.settle();
    expect(find.text('Against invoice'), findsOneWidget);
    expect(find.text(invoice.number!), findsOneWidget);

    await app.close();
  });

  testWidgets('will not record more than is due', (tester) async {
    final app = await AppHarness.start(tester);
    final invoice = await issueInvoice(tester, app);
    await app.go('/invoices/${invoice.id}');

    await recordPayment(tester, app, amount: '2000');
    expect(find.textContaining('more than the ₹1,180.00'), findsOneWidget);
    final payments = await tester.runAsync(
      () => app.get<PaymentRepository>().list(),
    );
    expect(payments, isEmpty);

    await app.close();
  });

  testWidgets('invoices filter by payment state', (tester) async {
    final app = await AppHarness.start(tester);
    final now = DateTime.now();
    final late = await issueInvoice(
      tester,
      app,
      on: DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 40)),
      due: DateTime.utc(
        now.year,
        now.month,
        now.day,
      ).subtract(const Duration(days: 10)),
    );
    final current = await issueInvoice(tester, app);
    await app.go('/invoices');

    // The filters scroll sideways when the list is narrow.
    Future<void> filter(String label) async {
      final chip = find.widgetWithText(ChoiceChip, label);
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await app.settle();
    }

    await filter('Overdue');
    expect(find.textContaining(late.number!), findsOneWidget);
    expect(find.textContaining(current.number!), findsNothing);

    await filter('Unpaid');
    expect(find.textContaining(late.number!), findsOneWidget);
    expect(find.textContaining(current.number!), findsOneWidget);

    await filter('Paid');
    expect(find.textContaining('INV/'), findsNothing);

    await app.close();
  });
}
