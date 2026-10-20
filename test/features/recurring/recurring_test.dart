import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/recurring/data/recurring_repository.dart';
import 'package:invoice_generator/features/recurring/domain/recurring_profile.dart';
import 'package:invoice_generator/features/recurring/domain/schedule.dart';

void main() {
  group('schedule', () {
    test('monthly runs keep the day, or use the last day of short months', () {
      final start = DateTime.utc(2026, 1, 31);
      expect(
        [
          for (var n = 0; n < 4; n++)
            RecurrenceFrequency.monthly.occurrence(start, n),
        ],
        [
          DateTime.utc(2026, 1, 31),
          DateTime.utc(2026, 2, 28),
          DateTime.utc(2026, 3, 31),
          DateTime.utc(2026, 4, 30),
        ],
      );
      expect(
        RecurrenceFrequency.monthly.occurrence(DateTime.utc(2027, 12, 15), 2),
        DateTime.utc(2028, 2, 15),
      );
    });

    test('weekly, quarterly and yearly steps', () {
      final start = DateTime.utc(2024, 2, 29);
      expect(
        RecurrenceFrequency.weekly.occurrence(start, 2),
        DateTime.utc(2024, 3, 14),
      );
      expect(
        RecurrenceFrequency.quarterly.occurrence(start, 1),
        DateTime.utc(2024, 5, 29),
      );
      expect(
        RecurrenceFrequency.yearly.occurrence(start, 1),
        DateTime.utc(2025, 2, 28),
      );
    });

    RecurringProfile profile({
      int generated = 0,
      DateTime? end,
      bool active = true,
    }) => RecurringProfile(
      id: 'r1',
      template: Document(
        id: 'template',
        type: DocumentType.invoice,
        issueDate: DateTime.utc(2026, 1, 1),
        createdAt: DateTime(2026),
      ),
      frequency: RecurrenceFrequency.monthly,
      startDate: DateTime.utc(2026, 1, 10),
      endDate: end,
      generatedCount: generated,
      active: active,
      createdAt: DateTime(2026),
    );

    test('lists every missed run up to today', () {
      expect(profile().dueRuns(DateTime(2026, 3, 12, 8)), [
        DateTime.utc(2026, 1, 10),
        DateTime.utc(2026, 2, 10),
        DateTime.utc(2026, 3, 10),
      ]);
      expect(profile(generated: 2).dueRuns(DateTime(2026, 3, 12)), [
        DateTime.utc(2026, 3, 10),
      ]);
      expect(profile(generated: 3).dueRuns(DateTime(2026, 3, 12)), isEmpty);
    });

    test('stops at the end date and while paused', () {
      final ending = profile(end: DateTime.utc(2026, 2, 20));
      expect(ending.dueRuns(DateTime(2026, 6, 1)).length, 2);
      expect(ending.runDate(2), isNull);
      expect(profile(active: false).dueRuns(DateTime(2026, 6, 1)), isEmpty);
    });
  });

  group('catching up', () {
    late AppDatabase db;
    late DocumentRepository documents;
    late RecurringRepository recurring;
    var ids = 0;

    final business = Business(
      id: 'b1',
      ownerUid: 'u1',
      legalName: 'Acme',
      stateCode: '29',
      defaultDueDays: 15,
      createdAt: DateTime(2026),
    );
    final invoice = Document(
      id: 'inv1',
      type: DocumentType.invoice,
      number: 'INV/2025-26/0009',
      status: DocumentStatus.issued,
      customerId: 'c1',
      party: const Party(
        name: 'Globex',
        address: Address(stateCode: '29'),
      ),
      placeOfSupply: '29',
      issueDate: DateTime.utc(2026, 1, 5),
      dueDate: DateTime.utc(2026, 1, 12),
      lines: const [
        DocumentLine(id: 'l1', description: 'Retainer', ratePaise: 1000000),
      ],
      notes: 'Monthly retainer',
      createdAt: DateTime(2026),
    );

    setUp(() async {
      db = await AppDatabase.inMemory();
      ids = 0;
      final stores = Stores(db);
      documents = DocumentRepository(
        stores.documents,
        newId: () => 'd${ids++}',
      );
      recurring = RecurringRepository(
        stores.recurring,
        documents,
        clock: () => DateTime(2026, 4, 2, 9),
        newId: () => 'r${ids++}',
      );
    });

    tearDown(() => db.close());

    test('makes each missed invoice once, dated on its run', () async {
      final profile = await recurring.createFrom(
        invoice,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 1, 31),
      );
      expect(profile.nextRun, DateTime.utc(2026, 1, 31));

      final made = await recurring.catchUp(business);
      expect(made.map((d) => d.issueDate), [
        DateTime.utc(2026, 1, 31),
        DateTime.utc(2026, 2, 28),
        DateTime.utc(2026, 3, 31),
      ]);
      final first = made.first;
      expect(first.isDraft, isTrue);
      expect(first.recurringId, profile.id);
      expect(first.party!.name, 'Globex');
      expect(first.lines.single.description, 'Retainer');
      expect(first.notes, 'Monthly retainer');
      // The template's 7 days to pay carry over.
      expect(first.dueDate, DateTime.utc(2026, 2, 7));
      expect(first.totalPaise, 1180000);

      final after = (await recurring.byId(profile.id))!;
      expect(after.generatedCount, 3);
      expect(after.nextRun, DateTime.utc(2026, 4, 30));

      expect(await recurring.catchUp(business), isEmpty);
      expect(await recurring.invoicesOf(after), hasLength(3));
    });

    test('issues and numbers the invoices when asked to', () async {
      await recurring.createFrom(
        invoice,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 2, 1),
        issueAutomatically: true,
      );
      final made = await recurring.catchUp(business);
      expect(made.map((d) => d.number), [
        'INV/2025-26/0001',
        'INV/2025-26/0002',
        'INV/2026-27/0001',
      ]);
    });

    test('an invoice another device already made is not made again', () async {
      final profile = await recurring.createFrom(
        invoice,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime.utc(2026, 3, 15),
      );
      final elsewhere = recurring.invoiceFor(
        profile,
        DateTime.utc(2026, 3, 15),
        business,
      );
      await documents.save(elsewhere, business);

      expect(await recurring.catchUp(business), isEmpty);
      expect((await recurring.byId(profile.id))!.generatedCount, 1);
    });

    test('paused schedules make nothing', () async {
      final profile = await recurring.createFrom(
        invoice,
        frequency: RecurrenceFrequency.weekly,
        startDate: DateTime.utc(2026, 3, 1),
      );
      await recurring.setActive(profile, false);
      expect(await recurring.catchUp(business), isEmpty);
    });
  });
}
