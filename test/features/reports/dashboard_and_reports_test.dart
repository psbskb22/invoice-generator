import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/data/payment_repository.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';

import '../../support/app_harness.dart';

void main() {
  final globex = Customer(
    id: 'c1',
    name: 'Globex Industries',
    gstin: '27AAPFU0939F1ZV',
    billingAddress: const Address(city: 'Pune', stateCode: '27'),
    createdAt: DateTime(2026),
  );

  /// Issues ₹1,000 + 18% IGST, due ten days ago, with ₹180 paid.
  Future<Document> seedOverdue(WidgetTester tester, AppHarness app) async {
    final invoice = await tester.runAsync(() async {
      final documents = app.get<DocumentRepository>();
      final now = DateTime.now();
      final today = DateTime.utc(now.year, now.month, now.day);
      final issued = await documents.issue(
        documents
            .newDraft(DocumentType.invoice, testBusiness, customer: globex)
            .copyWith(
              issueDate: today,
              dueDate: today.subtract(const Duration(days: 10)),
              lines: const [
                DocumentLine(
                  id: 'l1',
                  description: 'Consulting',
                  ratePaise: 100000,
                  hsnSac: '998311',
                ),
              ],
            ),
        testBusiness,
      );
      final payments = app.get<PaymentRepository>();
      final draft = await payments.newPayment(issued);
      await payments.record(
        Payment(
          id: draft.id,
          documentId: issued.id,
          date: draft.date,
          amountPaise: 18000,
          createdAt: now,
        ),
        issued,
        testBusiness,
      );
      return issued;
    });
    return invoice!;
  }

  testWidgets('a new business is welcomed with the first steps', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    expect(find.text('Welcome!'), findsOneWidget);
    expect(find.text('Add a customer'), findsOneWidget);
    await app.close();
  });

  testWidgets('the dashboard shows sales, what is owed and overdue', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final invoice = await seedOverdue(tester, app);
    await app.go('/invoices');
    await app.go('/dashboard');

    expect(find.text('Sales this month'), findsOneWidget);
    expect(find.text('₹1,180.00'), findsWidgets);
    expect(find.text('Outstanding'), findsOneWidget);
    expect(find.text('₹1,000.00'), findsWidgets);
    expect(find.text('₹1,000.00 overdue'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.textContaining('10 days overdue'), findsOneWidget);
    expect(find.text('Globex Industries'), findsWidgets);

    await tester.tap(find.textContaining('10 days overdue'));
    await app.settle();
    expect(
      app.router.routerDelegate.currentConfiguration.uri.path,
      '/invoices/${invoice.id}',
    );

    await app.close();
  });

  testWidgets('reports switch between sales, receivables and GST', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    await seedOverdue(tester, app);
    await app.go('/reports');

    expect(find.text('Sales summary'), findsOneWidget);
    expect(find.text('Net sales'), findsWidgets);

    await tester.tap(find.text('Receivables'));
    await app.settle();
    expect(find.text('Unpaid invoices'), findsOneWidget);
    expect(find.text('1–30 days'), findsOneWidget);

    await tester.tap(find.text('GSTR-1'));
    await app.settle();
    expect(find.text('B2B'), findsOneWidget);
    expect(find.text('27AAPFU0939F1ZV'), findsOneWidget);
    expect(find.text('27-Maharashtra'), findsOneWidget);

    await tester.tap(find.text('GSTR-3B'));
    await app.settle();
    expect(find.text('3.1(a) Taxable outward supplies'), findsOneWidget);
    expect(find.text('1,000.00'), findsWidgets);

    await app.close();
  });
}
