import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/customers/data/customer_repository.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  final globex = Customer(
    id: 'c1',
    name: 'Globex Industries',
    gstin: '27AAPFU0939F1ZV',
    billingAddress: const Address(city: 'Pune', stateCode: '27'),
    createdAt: DateTime(2026),
  );

  testWidgets('issues a numbered invoice for a customer', (tester) async {
    final app = await AppHarness.start(tester);
    await tester.runAsync(() => app.get<CustomerRepository>().save(globex));
    await app.go('/invoices/new?customer=c1');

    expect(find.widgetWithText(AppBar, 'New invoice'), findsOneWidget);
    expect(find.text('Globex Industries'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Item or description'),
      'Consulting',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Rate'), '1000');
    await tester.pump();
    // Maharashtra is another state: 18% IGST on ₹1,000.
    expect(find.text('IGST'), findsOneWidget);
    expect(find.text('₹1,180.00'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'Issue'));
    await app.settle();

    final invoices = await tester.runAsync(
      () => app.get<DocumentRepository>().list(type: DocumentType.invoice),
    );
    final invoice = invoices!.single;
    expect(invoice.number, 'INV/${invoice.financialYear}/0001');
    expect(invoice.totalPaise, 118000);
    expect(invoice.lines.single.description, 'Consulting');
    expect(
      app.router.routerDelegate.currentConfiguration.uri.path,
      '/invoices/${invoice.id}',
    );
    expect(find.text(invoice.number!), findsWidgets);

    await app.close();
  });

  testWidgets('will not issue without a customer', (tester) async {
    final app = await AppHarness.start(tester);
    await app.go('/invoices/new');

    await tester.tap(find.widgetWithText(FilledButton, 'Issue'));
    await app.settle();

    expect(find.text('Choose a customer first.'), findsOneWidget);
    final invoices = await tester.runAsync(
      () => app.get<DocumentRepository>().list(type: DocumentType.invoice),
    );
    expect(invoices, isEmpty);

    await app.close();
  });

  testWidgets('a saved draft can be deleted from its detail page', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final draft = await tester.runAsync(() {
      final documents = app.get<DocumentRepository>();
      return documents.save(
        documents.newDraft(DocumentType.invoice, testBusiness),
        testBusiness,
      );
    });
    await app.go('/invoices/${draft!.id}');

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete draft'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await app.settle();

    expect(
      await tester.runAsync(() => app.get<DocumentRepository>().byId(draft.id)),
      isNull,
    );
    expect(
      app.router.routerDelegate.currentConfiguration.uri.path,
      '/invoices',
    );

    await app.close();
  });
}
