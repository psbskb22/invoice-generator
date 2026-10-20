import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/documents/domain/document_numbering.dart';

void main() {
  late AppDatabase db;
  late DocumentRepository documents;
  var today = DateTime(2026, 10, 21, 10);
  var ids = 0;

  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders',
    stateCode: '29',
    createdAt: DateTime(2026),
    defaultDueDays: 30,
    defaultTerms: 'Payment within 30 days',
  );
  final customer = Customer(
    id: 'c1',
    name: 'Globex',
    gstin: '27AAPFU0939F1ZV',
    billingAddress: const Address(city: 'Pune', stateCode: '27'),
    createdAt: DateTime(2026),
  );
  const line = DocumentLine(
    id: 'l1',
    description: 'Consulting',
    quantity: 2,
    ratePaise: 50000,
    gstRateBp: 1800,
  );

  setUp(() async {
    db = await AppDatabase.inMemory();
    today = DateTime(2026, 10, 21, 10);
    ids = 0;
    documents = DocumentRepository(
      Stores(db).documents,
      clock: () => today,
      newId: () => 'id${ids++}',
    );
  });

  tearDown(() => db.close());

  Future<Document> issueInvoice({DateTime? on}) async {
    final draft = documents.newDraft(
      DocumentType.invoice,
      business,
      customer: customer,
    );
    return documents.issue(
      draft.copyWith(lines: [line], issueDate: on),
      business,
    );
  }

  test('a new draft takes the business defaults and the customer', () {
    final draft = documents.newDraft(
      DocumentType.invoice,
      business,
      customer: customer,
    );

    expect(draft.isDraft, isTrue);
    expect(draft.number, isNull);
    expect(draft.issueDate, DateTime.utc(2026, 10, 21));
    expect(draft.dueDate, DateTime.utc(2026, 11, 20));
    expect(draft.placeOfSupply, '27');
    expect(draft.party!.name, 'Globex');
    expect(draft.terms, 'Payment within 30 days');
  });

  test('saving keeps the total in step with the lines', () async {
    final draft = documents.newDraft(
      DocumentType.invoice,
      business,
      customer: customer,
    );
    final saved = await documents.save(draft.copyWith(lines: [line]), business);

    // Inter-state (Karnataka → Maharashtra): 1000 + 18% IGST.
    expect(saved.totalPaise, 118000);
    expect((await documents.byId(saved.id))!.totalPaise, 118000);
  });

  test('issuing numbers invoices consecutively within the year', () async {
    final first = await issueInvoice();
    final second = await issueInvoice();

    expect(first.number, 'INV/2026-27/0001');
    expect(second.number, 'INV/2026-27/0002');
    expect(second.financialYear, '2026-27');
    expect(second.status, DocumentStatus.issued);
  });

  test('each type has its own series, and the year restarts it', () async {
    await issueInvoice();
    final quote = await documents.issue(
      documents.newDraft(DocumentType.quote, business),
      business,
    );
    final nextYear = await issueInvoice(on: DateTime.utc(2027, 4, 2));

    expect(quote.number, 'QT/2026-27/0001');
    expect(nextYear.number, 'INV/2027-28/0001');
  });

  test('a voided invoice keeps its number in the series', () async {
    final first = await issueInvoice();
    await documents.voidDocument(first, business);

    expect((await issueInvoice()).number, 'INV/2026-27/0002');
  });

  test('only drafts can be deleted or issued', () async {
    final issued = await issueInvoice();

    expect(() => documents.deleteDraft(issued), throwsStateError);
    expect(() => documents.issue(issued, business), throwsStateError);
  });

  test('deleting a draft removes it', () async {
    final draft = await documents.save(
      documents.newDraft(DocumentType.invoice, business),
      business,
    );
    await documents.deleteDraft(draft);

    expect(await documents.byId(draft.id), isNull);
  });

  test('duplicating copies the lines into a new, dated-today draft', () async {
    final issued = await issueInvoice();
    today = DateTime(2026, 12, 1, 9);

    final copy = documents.duplicate(issued, business);

    expect(copy.id, isNot(issued.id));
    expect(copy.isDraft, isTrue);
    expect(copy.number, isNull);
    expect(copy.issueDate, DateTime.utc(2026, 12, 1));
    expect(copy.lines.single.description, 'Consulting');
    expect(copy.lines.single.id, isNot('l1'));
  });

  test('lists by type and status, newest first', () async {
    final older = await issueInvoice(on: DateTime.utc(2026, 9, 1));
    final newer = await issueInvoice();
    await documents.save(
      documents.newDraft(DocumentType.quote, business),
      business,
    );

    final invoices = await documents.list(type: DocumentType.invoice);
    expect(invoices.map((d) => d.id), [newer.id, older.id]);
    final drafts = await documents.list(
      type: DocumentType.invoice,
      statuses: {DocumentStatus.draft},
    );
    expect(drafts, isEmpty);
  });

  test('finds numbers that clash after an offline double issue', () async {
    final first = await issueInvoice();
    final other = documents.newDraft(DocumentType.invoice, business);
    await documents.save(
      other.copyWith(number: first.number, status: DocumentStatus.issued),
      business,
    );

    expect(await documents.clashingNumbers(DocumentType.invoice), {
      first.number,
    });
  });

  group('numbering rules', () {
    test('prefixes must keep numbers within 16 characters', () {
      expect(DocumentNumbering.validatePrefix('INV', 4), isNull);
      expect(DocumentNumbering.validatePrefix('INVO', 4), contains('16'));
      expect(DocumentNumbering.validatePrefix('INVO', 3), isNull);
      expect(DocumentNumbering.validatePrefix('IN V', 4), contains('letters'));
    });

    test('the next number follows the highest, ignoring other series', () {
      expect(
        DocumentNumbering.next(
          ['INV/2026-27/0007', 'INV/2025-26/0042', 'QT/2026-27/0099'],
          prefix: 'INV',
          financialYear: '2026-27',
          digits: 4,
        ),
        'INV/2026-27/0008',
      );
    });
  });
}
