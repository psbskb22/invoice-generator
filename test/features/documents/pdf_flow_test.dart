import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/app/shell/app_shell.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/session/session_controller.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/documents/pdf/pdf_template.dart';
import 'package:invoice_generator/features/documents/presentation/pdf/document_pdf_preview.dart';
import 'package:invoice_generator/features/documents/presentation/pdf/pdf_actions.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  final globex = Customer(
    id: 'c1',
    name: 'Globex Industries',
    billingAddress: const Address(city: 'Pune', stateCode: '27'),
    createdAt: DateTime(2026),
  );

  Future<Document> issueInvoice(WidgetTester tester, AppHarness app) async {
    final issued = await tester.runAsync(() {
      final documents = app.get<DocumentRepository>();
      final draft = documents.newDraft(
        DocumentType.invoice,
        testBusiness,
        customer: globex,
      );
      return documents.issue(
        draft.copyWith(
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

  String path(AppHarness app) =>
      app.router.routerDelegate.currentConfiguration.uri.path;

  test('Ctrl+P has a PDF to show only on an open document', () {
    expect(AppShell.pdfPathFor('/invoices/abc'), '/invoices/abc/pdf');
    expect(AppShell.pdfPathFor('/credit-notes/x'), '/credit-notes/x/pdf');
    expect(AppShell.pdfPathFor('/invoices/new'), isNull);
    expect(AppShell.pdfPathFor('/invoices'), isNull);
    expect(AppShell.pdfPathFor('/invoices/abc/edit'), isNull);
    expect(AppShell.pdfPathFor('/customers/c1'), isNull);
  });

  testWidgets('a document opens as a PDF, and its template can change', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    final invoice = await issueInvoice(tester, app);
    await app.go('/invoices/${invoice.id}');

    await tester.tap(find.byTooltip('View PDF (Ctrl+P)'));
    await app.settle();
    expect(path(app), '/invoices/${invoice.id}/pdf');
    expect(find.widgetWithText(AppBar, invoice.number!), findsOneWidget);
    // Widget tests have no PDF renderer; the page says so instead.
    expect(find.text('Preview is not available here'), findsOneWidget);
    expect(find.text(PdfActions.exportLabel), findsOneWidget);

    await tester.tap(find.byTooltip('Template: Classic'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<PdfTemplate>, 'Modern'),
    );
    await app.settle();
    final saved = await tester.runAsync(
      () => app.get<DocumentRepository>().byId(invoice.id),
    );
    expect(saved!.templateId, 'modern');
    expect(find.byTooltip('Template: Modern'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await app.settle();
    expect(path(app), '/invoices/${invoice.id}');

    await app.close();
  });

  testWidgets('Ctrl+P on an open document shows its PDF', (tester) async {
    final app = await AppHarness.start(tester);
    final invoice = await issueInvoice(tester, app);
    await app.go('/invoices/${invoice.id}');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await app.settle();
    expect(path(app), '/invoices/${invoice.id}/pdf');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await app.settle();
    expect(path(app), '/invoices/${invoice.id}');

    await app.close();
  });

  testWidgets('on desktop the editor shows the PDF beside the form', (
    tester,
  ) async {
    final app = await AppHarness.start(tester);
    await app.go('/invoices/new');

    expect(find.text('Preview · Classic'), findsOneWidget);
    expect(find.byType(DocumentPdfPreview), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);

    await tester.tap(find.byTooltip('Hide preview (Ctrl+P)'));
    await tester.pump();
    expect(find.byType(DocumentPdfPreview), findsNothing);
    expect(find.text('Summary'), findsOneWidget);

    // The choice lasts while the app runs; put it back for other tests.
    await tester.tap(find.byTooltip('Preview (Ctrl+P)'));
    await tester.pump();
    expect(find.byType(DocumentPdfPreview), findsOneWidget);

    await app.close();
  });

  testWidgets('on phones the editor opens the preview full screen', (
    tester,
  ) async {
    final app = await AppHarness.start(tester, size: const Size(400, 860));
    await app.go('/invoices/new');
    expect(find.byType(DocumentPdfPreview), findsNothing);

    await tester.tap(find.byTooltip('Preview (Ctrl+P)'));
    await tester.pumpAndSettle();
    expect(find.text('Preview: Classic'), findsOneWidget);
    expect(find.byType(DocumentPdfPreview), findsOneWidget);

    await tester.tap(find.byType(CloseButton).last);
    await tester.pumpAndSettle();
    expect(find.byType(DocumentPdfPreview), findsNothing);

    await app.close();
  });

  testWidgets('settings save the template and colour', (tester) async {
    final app = await AppHarness.start(tester);
    // The settings form insists on a valid GSTIN for a registered business.
    await tester.runAsync(
      () => app.session.updateBusiness(
        Business.fromJson({
          ...testBusiness.toJson(),
          'gstin': '27AAPFU0939F1ZV',
          'stateCode': '27',
          'address': const Address(city: 'Pune', stateCode: '27').toJson(),
        }),
      ),
    );
    await app.go('/settings');

    await tester.scrollUntilVisible(
      find.text('Invoice design'),
      300,
      scrollable: find
          .descendant(of: find.byType(Form), matching: find.byType(Scrollable))
          .first,
    );
    final compact = find.widgetWithText(ChoiceChip, 'Compact');
    await tester.ensureVisible(compact);
    await tester.pump();
    await tester.tap(compact);
    await tester.pump();
    expect(find.text('Smaller type, more lines per page'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Rose'));
    await tester.pump();
    await tester.tap(find.byTooltip('Rose'));
    await tester.pump();

    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await app.settle();

    final business = (app.session.state.value as SessionReady).business;
    expect(business.templateId, 'compact');
    expect(business.accentColor, 0xFF9F1239);

    await app.close();
  });
}
