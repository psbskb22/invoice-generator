import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/recurring/data/recurring_repository.dart';
import 'package:invoice_generator/features/recurring/domain/recurring_profile.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  final rao = Customer(
    id: 'c1',
    name: 'Rao & Sons',
    billingAddress: const Address(city: 'Mysuru', stateCode: '29'),
    createdAt: DateTime(2026),
  );

  /// ₹1,000 plus 9% CGST and 9% SGST: ₹1,180.
  Future<Document> issue(
    WidgetTester tester,
    AppHarness app,
    DocumentType type,
  ) async {
    final issued = await tester.runAsync(() {
      final documents = app.get<DocumentRepository>();
      return documents.issue(
        documents
            .newDraft(type, testBusiness, customer: rao)
            .copyWith(
              lines: const [
                DocumentLine(
                  id: 'l1',
                  description: 'Office chairs',
                  quantity: 4,
                  ratePaise: 25000,
                ),
              ],
            ),
        testBusiness,
      );
    });
    return issued!;
  }

  String path(AppHarness app) =>
      app.router.routerDelegate.currentConfiguration.uri.path;

  Future<void> menu(WidgetTester tester, AppHarness app, String item) async {
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await app.settle();
  }

  testWidgets('a quote converts into an invoice draft with its lines', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final quote = await issue(tester, app, DocumentType.quote);
    await app.go('/quotes/${quote.id}');
    expect(find.text(quote.number!), findsWidgets);

    await menu(tester, app, 'Mark accepted');
    expect(find.text('Accepted'), findsWidgets);

    await tester.tap(find.widgetWithText(FilledButton, 'Convert to invoice'));
    await app.settle();
    expect(path(app), matches(RegExp(r'^/invoices/[^/]+/edit$')));
    expect(find.widgetWithText(AppBar, 'Edit draft'), findsOneWidget);
    expect(find.text('Office chairs'), findsOneWidget);

    await app.go('/quotes/${quote.id}');
    expect(find.text('Invoiced'), findsWidgets);
    expect(find.textContaining('Invoiced as draft'), findsOneWidget);

    await app.close();
  });

  testWidgets('a credit note against an invoice reduces what is due', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final invoice = await issue(tester, app, DocumentType.invoice);
    await app.go('/invoices/${invoice.id}');

    await menu(tester, app, 'Issue a credit note');
    expect(path(app), '/credit-notes/new');
    expect(find.text('Against invoice'), findsOneWidget);
    expect(find.textContaining(invoice.number!), findsWidgets);
    expect(find.widgetWithText(AppBar, 'New credit note'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Issue'));
    await app.settle();
    final notes = await tester.runAsync(
      () => app.get<DocumentRepository>().list(type: DocumentType.creditNote),
    );
    final note = notes!.single;
    expect(note.number, 'CN/${note.financialYear}/0001');
    expect(path(app), '/credit-notes/${note.id}');
    expect(
      find.textContaining('Against invoice ${invoice.number}'),
      findsOneWidget,
    );

    await app.go('/invoices/${invoice.id}');
    expect(find.text('Credited'), findsWidgets);
    expect(find.widgetWithText(FilledButton, 'Record payment'), findsNothing);
    expect(find.textContaining('Credit note ₹1,180.00'), findsOneWidget);

    await app.close();
  });

  testWidgets('a new credit note starts by choosing the invoice', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final invoice = await issue(tester, app, DocumentType.invoice);
    await app.go('/credit-notes');

    await tester.tap(find.widgetWithText(FilledButton, 'New').first);
    await app.settle();
    expect(find.text('Credit which invoice?'), findsOneWidget);
    await tester.tap(find.textContaining(invoice.number!).last);
    await app.settle();

    expect(path(app), '/credit-notes/new');
    expect(find.text('Against invoice'), findsOneWidget);

    await app.close();
  });

  testWidgets('an invoice repeats on a schedule', (tester) async {
    final app = await AppHarness.start(tester);
    final invoice = await issue(tester, app, DocumentType.invoice);
    await app.go('/invoices/${invoice.id}');

    await menu(tester, app, 'Repeat on a schedule');
    expect(find.text('Repeat ${invoice.number}'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await app.settle();

    final profiles = await tester.runAsync(
      () => app.get<RecurringRepository>().list(),
    );
    final profile = profiles!.single;
    expect(profile.frequency, RecurrenceFrequency.monthly);
    expect(profile.template.lines.single.description, 'Office chairs');
    expect(path(app), '/recurring/${profile.id}');
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.textContaining('Monthly · next'), findsWidgets);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Pause'));
    await app.settle();
    expect(find.textContaining('Monthly · paused'), findsWidgets);

    await app.close();
  });
}
