import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';
import 'package:invoice_generator/features/documents/data/document_repository.dart';
import 'package:invoice_generator/features/documents/domain/document.dart';
import 'package:invoice_generator/features/documents/pdf/printable_document.dart';
import 'package:invoice_generator/features/documents/presentation/widgets/document_status_chip.dart';
import 'package:invoice_generator/features/payments/data/payment_repository.dart';
import 'package:invoice_generator/features/payments/domain/invoice_balance.dart';
import 'package:invoice_generator/features/payments/domain/payment.dart';

void main() {
  late AppDatabase db;
  late DocumentRepository documents;
  late PaymentRepository payments;
  var ids = 0;

  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders',
    stateCode: '29',
    defaultNotes: 'Thank you!',
    createdAt: DateTime(2026),
  );
  final customer = Customer(
    id: 'c1',
    name: 'Rao & Sons',
    billingAddress: const Address(city: 'Mysuru', stateCode: '29'),
    createdAt: DateTime(2026),
  );
  // ₹1,000 + 18% GST = ₹1,180 each.
  const lines = [
    DocumentLine(
      id: 'l1',
      description: 'Chairs',
      quantity: 4,
      ratePaise: 25000,
    ),
  ];

  setUp(() async {
    db = await AppDatabase.inMemory();
    ids = 0;
    final stores = Stores(db);
    documents = DocumentRepository(
      stores.documents,
      clock: () => DateTime(2026, 10, 21, 10),
      newId: () => 'id${ids++}',
    );
    payments = PaymentRepository(
      stores.payments,
      credits: documents,
      clock: () => DateTime(2026, 10, 21, 10),
      newId: () => 'p${ids++}',
    );
  });

  tearDown(() => db.close());

  Future<Document> issued(DocumentType type) => documents.issue(
    documents
        .newDraft(type, business, customer: customer)
        .copyWith(lines: lines),
    business,
  );

  group('credit notes', () {
    test(
      'start from the invoice: customer, place of supply and lines',
      () async {
        final invoice = await issued(DocumentType.invoice);
        final note = documents.creditNoteFor(invoice, business);

        expect(note.type, DocumentType.creditNote);
        expect(note.isDraft, isTrue);
        expect(note.relatedId, invoice.id);
        expect(note.party, invoice.party);
        expect(note.placeOfSupply, invoice.placeOfSupply);
        expect(note.lines.single.description, 'Chairs');
        expect(note.lines.single.id, isNot('l1'));
        expect(note.dueDate, isNull);
      },
    );

    test('are numbered in their own series and reduce the balance', () async {
      final invoice = await issued(DocumentType.invoice);
      final draft = documents.creditNoteFor(invoice, business);
      // One chair of four comes back.
      final note = await documents.issue(
        draft.copyWith(
          lines: [
            DocumentLine(
              id: draft.lines.single.id,
              description: 'Chairs returned',
              quantity: 1,
              ratePaise: 25000,
            ),
          ],
        ),
        business,
      );

      expect(note.number, 'CN/2026-27/0001');
      expect(note.totalPaise, 29500);
      expect(await documents.creditedFor(invoice.id), 29500);
      expect(await documents.creditedByInvoice(), {invoice.id: 29500});

      final balance = await payments.balanceOf(invoice);
      expect(balance.creditedPaise, 29500);
      expect(balance.balancePaise, 118000 - 29500);
    });

    test('cannot credit more than the invoice has left', () async {
      final invoice = await issued(DocumentType.invoice);
      await documents.issue(
        documents.creditNoteFor(invoice, business),
        business,
      );

      await expectLater(
        documents.issue(documents.creditNoteFor(invoice, business), business),
        throwsA(
          isA<IssueRejected>().having(
            (e) => e.message,
            'message',
            contains('₹0.00 left to credit'),
          ),
        ),
      );
    });

    test('need an issued invoice', () async {
      final orphan = documents.newDraft(DocumentType.creditNote, business);
      await expectLater(
        documents.issue(orphan.copyWith(lines: lines), business),
        throwsA(isA<IssueRejected>()),
      );
    });

    test('a fully credited invoice shows as credited, then payments are '
        'refused', () async {
      final invoice = await issued(DocumentType.invoice);
      await documents.issue(
        documents.creditNoteFor(invoice, business),
        business,
      );

      final balance = await payments.balanceOf(invoice);
      expect(balance.state(DateTime(2026, 10, 22)), PaymentState.credited);
      final draft = await payments.newPayment(invoice);
      expect(draft.amountPaise, 0);
      await expectLater(
        payments.record(
          Payment(
            id: draft.id,
            documentId: invoice.id,
            date: draft.date,
            amountPaise: 100,
            createdAt: DateTime(2026),
          ),
          invoice,
          business,
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('print the invoice they are against', () async {
      final invoice = await issued(DocumentType.invoice);
      final note = await documents.issue(
        documents.creditNoteFor(invoice, business),
        business,
      );
      final p = PrintableDocument.of(note, business, related: invoice);
      expect(p.title, 'Credit Note');
      expect(p.facts.last, (
        'Against invoice',
        '${invoice.number} dated 21 Oct 2026',
      ));
    });

    test(
      'an invoice PDF lists credit notes and payments before the balance',
      () async {
        final invoice = await issued(DocumentType.invoice);
        final p = PrintableDocument.of(
          invoice,
          business,
          paidPaise: 50000,
          creditedPaise: 29500,
        );
        expect(p.totalRows.reversed.take(4).map((r) => (r.label, r.paise)), [
          ('Balance due', 38500),
          ('Paid', -50000),
          ('Credit notes', -29500),
          ('Total', 118000),
        ]);
        expect(p.amountDuePaise, 38500);
      },
    );
  });

  group('quotes', () {
    test('convert into a draft invoice with the same lines', () async {
      final quote = await issued(DocumentType.quote);
      expect(quote.number, 'QT/2026-27/0001');

      final invoice = await documents.convertQuote(quote, business);
      expect(invoice.type, DocumentType.invoice);
      expect(invoice.isDraft, isTrue);
      expect(invoice.relatedId, quote.id);
      expect(invoice.party, quote.party);
      expect(invoice.lines.single.description, 'Chairs');
      expect(invoice.lines.single.quantity, 4);
      expect(invoice.totalPaise, quote.totalPaise);
      expect(invoice.notes, 'Thank you!');

      final converted = (await documents.byId(quote.id))!;
      expect(converted.status, DocumentStatus.converted);
      expect(converted.relatedId, invoice.id);
    });

    test(
      'accepted quotes convert too; drafts and declined ones do not',
      () async {
        final accepted = await documents.setStatus(
          await issued(DocumentType.quote),
          DocumentStatus.accepted,
          business,
        );
        expect(
          (await documents.convertQuote(accepted, business)).relatedId,
          accepted.id,
        );

        final draft = await documents.save(
          documents.newDraft(DocumentType.quote, business),
          business,
        );
        expect(() => documents.convertQuote(draft, business), throwsStateError);
        final declined = await documents.setStatus(
          await issued(DocumentType.quote),
          DocumentStatus.declined,
          business,
        );
        expect(
          () => documents.convertQuote(declined, business),
          throwsStateError,
        );
      },
    );
  });

  test('issued quotes expire after their validity date', () {
    final quote = Document(
      id: 'q',
      type: DocumentType.quote,
      status: DocumentStatus.issued,
      issueDate: DateTime.utc(2026, 10, 1),
      dueDate: DateTime.utc(2026, 10, 15),
      createdAt: DateTime(2026),
    );
    expect(
      DocumentStateChip.isExpiredQuote(quote, DateTime(2026, 10, 15, 20)),
      isFalse,
    );
    expect(
      DocumentStateChip.isExpiredQuote(quote, DateTime(2026, 10, 16)),
      isTrue,
    );
    expect(
      DocumentStateChip.isExpiredQuote(
        quote.copyWith(status: DocumentStatus.accepted),
        DateTime(2026, 12),
      ),
      isFalse,
    );
  });

  test('balances combine payments and credit notes per invoice', () async {
    final first = await issued(DocumentType.invoice);
    final second = await issued(DocumentType.invoice);
    await documents.issue(documents.creditNoteFor(first, business), business);

    final balances = await payments.balances([first, second]);
    expect(balances[first.id]!.balancePaise, 0);
    expect(balances[second.id]!.balancePaise, 118000);
    expect(
      InvoiceBalance(
        totalPaise: 100,
        paidPaise: 60,
        creditedPaise: 40,
      ).state(DateTime(2026)),
      PaymentState.paid,
    );
  });
}
