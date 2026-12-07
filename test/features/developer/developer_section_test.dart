import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/features/business/presentation/pages/settings_page.dart';
import 'package:invoice_generator/features/customers/data/customer_repository.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

void main() {
  /// Settles until [finder] shows, for work that takes more than a few
  /// frames.
  Future<void> waitFor(AppHarness app, Finder finder) async {
    for (var i = 0; finder.evaluate().isEmpty; i++) {
      if (i == 100) fail('Timed out waiting for $finder');
      await app.settle();
    }
  }

  testWidgets('settings in debug builds can add test data and take it '
      'out again', (tester) async {
    final app = await AppHarness.start(tester);
    // No syncing: the fake server's live updates send every record again on
    // each write, which hundreds of records turn into more work than the
    // test clock gets through. Syncing test data is fast for real, and the
    // sync tests cover it.
    app.network.online = false;
    await app.go('/settings');

    final generate = find.text('Generate test data');
    await tester.scrollUntilVisible(
      generate,
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsPage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(generate);
    await app.settle();
    expect(find.text('Developer'), findsOneWidget);

    await tester.tap(generate);
    await app.settle();
    await tester.tap(find.widgetWithText(FilledButton, 'Generate'));
    await waitFor(app, find.textContaining('Added 12 customers'));

    expect(await app.get<CustomerRepository>().list(), hasLength(12));
    expect(
      await app.get<DocumentRepository>().list(type: DocumentType.invoice),
      isNotEmpty,
    );

    await tester.tap(find.text('Remove test data'));
    await app.settle();
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await waitFor(app, find.textContaining('Removed '));

    expect(await app.get<CustomerRepository>().list(), isEmpty);
    expect(
      await app.get<DocumentRepository>().list(type: DocumentType.invoice),
      isEmpty,
    );
    await app.close();
  });
}
