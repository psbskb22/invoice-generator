import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/core/gst/gst_calculator.dart';
import 'package:invoice_generator/core/gst/gst_rates.dart';
import 'package:invoice_generator/core/gst/gstin.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/developer/data/test_data_generator.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/payments/data/payment_repository.dart';
import 'package:invoice_generator/features/payments/domain/invoice_balance.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';
import 'package:invoice_generator/features/recurring/data/recurring_repository.dart';
import 'package:invoice_generator/features/reports/domain/ageing_report.dart';
import 'package:invoice_generator/features/reports/domain/gst_report.dart';
import 'package:invoice_generator/features/reports/domain/report_data.dart';
import 'package:invoice_generator/features/reports/domain/report_period.dart';

void main() {
  late AppDatabase db;
  late Stores stores;
  late DocumentRepository documents;
  late PaymentRepository payments;
  final now = DateTime(2026, 12, 7, 10);
  final today = DateTime.utc(2026, 12, 7);

  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders Pvt Ltd',
    stateCode: '29',
    createdAt: DateTime(2025),
    address: const Address(city: 'Bengaluru', stateCode: '29'),
  );

  setUp(() async {
    db = await AppDatabase.inMemory();
    stores = Stores(db);
    documents = DocumentRepository(stores.documents);
    payments = PaymentRepository(stores.payments, credits: documents);
  });

  tearDown(() => db.close());

  TestDataGenerator generator() =>
      TestDataGenerator(stores, business, clock: () => now);

  Future<List<Document>> all(DocumentType type) => documents.list(type: type);

  test('test data reaches every state the screens tell apart', () async {
    final summary = await generator().generate();
    expect(summary.customers, 12);
    expect(summary.items, 17);
    expect(summary.schedules, 4);

    final invoices = await all(DocumentType.invoice);
    final quotes = await all(DocumentType.quote);
    final notes = await all(DocumentType.creditNote);
    expect(summary.documents, invoices.length + quotes.length + notes.length);

    expect(invoices.map((d) => d.status).toSet(), {
      DocumentStatus.draft,
      DocumentStatus.issued,
      DocumentStatus.voided,
    });
    expect(quotes.map((d) => d.status).toSet(), {
      DocumentStatus.draft,
      DocumentStatus.issued,
      DocumentStatus.accepted,
      DocumentStatus.declined,
      DocumentStatus.converted,
    });
    expect(notes.map((d) => d.status).toSet(), {
      DocumentStatus.draft,
      DocumentStatus.issued,
    });

    final balances = await payments.balances(
      invoices.where(InvoiceBalance.tracks),
    );
    expect(
      balances.values.map((b) => b.state(today)).toSet(),
      PaymentState.values.toSet(),
    );
    expect(
      (await payments.list()).map((p) => p.method).toSet(),
      PaymentMethod.values.toSet(),
    );

    // Edge cases.
    expect(invoices.any((d) => d.reverseCharge), isTrue);
    expect(invoices.any((d) => d.pricesIncludeTax), isTrue);
    expect(invoices.any((d) => !d.isDraft && d.dueDate == null), isTrue);
    expect(invoices.any((d) => d.lines.length > 20), isTrue);
    expect(invoices.any((d) => d.isDraft && d.party == null), isTrue);
    expect(invoices.any((d) => d.lines.any((l) => l.discountBp > 0)), isTrue);
    expect({
      for (final invoice in invoices)
        for (final line in invoice.lines) line.gstRateBp,
    }, containsAll(GstRates.current));
    expect(
      invoices.map((d) => d.financialYear).whereType<String>().toSet(),
      containsAll(['2025-26', '2026-27']),
    );
    expect(await documents.clashingNumbers(DocumentType.invoice), isEmpty);
    expect(await documents.clashingNumbers(DocumentType.quote), isEmpty);
    expect(await documents.clashingNumbers(DocumentType.creditNote), isEmpty);

    // Customers: valid GSTINs, and one with nothing billed.
    final customers = await stores.customers.find();
    for (final customer in customers.where((c) => c.isRegistered)) {
      expect(Gstin.validate(customer.gstin!), isNull, reason: customer.name);
    }
    final billed = {for (final d in invoices) d.customerId};
    expect(customers.where((c) => !billed.contains(c.id)), isNotEmpty);

    // Recurring: running, upcoming, paused and ended, with invoices made.
    final profiles = await RecurringRepository(
      stores.recurring,
      documents,
    ).list();
    expect(
      profiles.where(
        (p) => p.active && p.issueAutomatically && p.generatedCount > 1,
      ),
      isNotEmpty,
    );
    expect(
      profiles.where(
        (p) => p.active && p.generatedCount == 0 && p.nextRun!.isAfter(today),
      ),
      isNotEmpty,
    );
    expect(profiles.where((p) => !p.active), isNotEmpty);
    expect(profiles.where((p) => p.nextRun == null), isNotEmpty);
    expect(
      invoices.where((d) => d.recurringId != null && !d.isDraft),
      isNotEmpty,
    );
    expect(
      invoices.where((d) => d.recurringId != null && d.isDraft),
      isNotEmpty,
    );
  });

  test('test data fills every bracket and table of the reports', () async {
    await generator().generate();
    final data = ReportData(
      business: business,
      documents: [
        ...await all(DocumentType.invoice),
        ...await all(DocumentType.creditNote),
      ],
      payments: await payments.list(),
    );

    final ageing = AgeingReport.of(data, today);
    for (final bucket in AgeBucket.values) {
      expect(ageing.total(bucket), greaterThan(0), reason: bucket.label);
    }

    expect(
      data.invoices.map((d) => d.totals.mode).toSet(),
      containsAll([TaxMode.intraState, TaxMode.interState]),
    );
    final gstr1 = Gstr1.of(data, ReportPeriod.financialYear('2026-27'));
    expect(gstr1.b2b, isNotEmpty);
    expect(gstr1.b2cl, isNotEmpty);
    expect(gstr1.b2cs, isNotEmpty);
    expect(gstr1.cdnr, isNotEmpty);
    expect(gstr1.cdnur, isNotEmpty);
    expect(gstr1.hsnB2b, isNotEmpty);
    expect(gstr1.hsnB2c, isNotEmpty);
    expect(gstr1.hasMissingHsn, isTrue);
  });

  test('generating again replaces the test data instead of adding to '
      'it', () async {
    final first = await generator().generate();
    final numbers = [
      for (final d in await all(DocumentType.invoice)) (d.id, d.number),
    ];

    final second = await generator().generate();
    expect(second.toString(), first.toString());
    expect([
      for (final d in await all(DocumentType.invoice)) (d.id, d.number),
    ], numbers);
    expect(await documents.clashingNumbers(DocumentType.invoice), isEmpty);
  });

  test('removing test data leaves the user\'s own records', () async {
    final own = Customer(
      id: 'own-customer',
      name: 'My Real Customer',
      createdAt: DateTime(2026, 12),
    );
    await stores.customers.save(own);
    final ownInvoice = await documents.issue(
      documents
          .newDraft(DocumentType.invoice, business, customer: own)
          .copyWith(
            lines: const [
              DocumentLine(id: 'l1', description: 'Work', ratePaise: 100000),
            ],
          ),
      business,
    );

    await generator().generate();
    final removed = await generator().remove();

    expect(removed, greaterThan(100));
    expect((await generator().summary()).total, 0);
    expect(await stores.customers.find(), [own]);
    expect(
      [for (final d in await all(DocumentType.invoice)) d.id],
      [ownInvoice.id],
    );
    expect(await all(DocumentType.quote), isEmpty);
    expect(await payments.list(), isEmpty);
    expect(await stores.items.find(), isEmpty);
    expect(await stores.recurring.find(), isEmpty);
    expect(await generator().remove(), 0);
  });
}
