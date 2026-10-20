import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/json.dart';
import '../../../core/data/local_store.dart';
import '../../../core/database/sql.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/financial_year.dart';
import '../../../core/gst/gst_calculator.dart';
import '../../business/domain/business.dart';
import '../../customers/domain/customer.dart';
import '../domain/document.dart';
import '../domain/document_numbering.dart';

/// A document that cannot be issued as it stands, with a message to show.
class IssueRejected implements Exception {
  const IssueRejected(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Credit notes issued against invoices, which reduce what is owed.
abstract interface class CreditLookup {
  /// Total of the issued credit notes against [invoiceId].
  Future<int> creditedFor(String invoiceId);

  /// Credited per invoice, for invoices that have credit notes.
  Future<Map<String, int>> creditedByInvoice();
}

/// Invoices, quotes and credit notes: drafts, issuing, numbering, totals.
class DocumentRepository implements CreditLookup {
  DocumentRepository(
    this._documents, {
    DateTime Function()? clock,
    String Function()? newId,
  }) : _clock = clock ?? DateTime.now,
       _newId = newId ?? const Uuid().v4;

  final LocalStore<Document> _documents;
  final DateTime Function() _clock;
  final String Function() _newId;

  /// Bumps whenever any document changes, here or through sync.
  Signal<int> get revision => _documents.revision;

  Future<Document?> byId(String id) => _documents.byId(id);

  /// Newest first.
  Future<List<Document>> list({
    required DocumentType type,
    Set<DocumentStatus>? statuses,
    String? customerId,
  }) {
    final conditions = [
      'type = ${Sql.value(type.name)}',
      if (statuses != null && statuses.isNotEmpty)
        'status IN ${Sql.list(statuses.map((s) => s.name))}',
      if (customerId != null) 'customer_id = ${Sql.value(customerId)}',
    ];
    return _documents.find(
      where: conditions.join(' AND '),
      orderBy: 'issue_date DESC',
    );
  }

  /// An unsaved draft filled with the business defaults.
  Document newDraft(
    DocumentType type,
    Business business, {
    Customer? customer,
  }) {
    final today = Json.dateOnly(_clock());
    return Document(
      id: _newId(),
      type: type,
      issueDate: today,
      dueDate: type == DocumentType.creditNote
          ? null
          : today.add(Duration(days: business.defaultDueDays)),
      customerId: customer?.id,
      party: customer == null ? null : partyFor(customer),
      placeOfSupply: customer?.stateCode ?? business.stateCode,
      notes: business.defaultNotes,
      terms: business.defaultTerms,
      createdAt: _clock(),
    );
  }

  /// The customer details to print on a document.
  static Party partyFor(Customer customer) => Party(
    name: customer.name,
    gstin: customer.gstin,
    address: customer.billingAddress,
    shippingAddress: customer.shippingAddress,
    email: customer.email,
    phone: customer.phone,
  );

  /// Saves [document] with its total brought up to date.
  Future<Document> save(Document document, Business business) async {
    final saved = withTotals(document, business);
    await _documents.save(saved);
    return saved;
  }

  /// Numbers [document] with the next number in its series and saves it as
  /// issued. Drafts only. Throws [IssueRejected] for a credit note that
  /// would credit more than its invoice has left.
  Future<Document> issue(Document document, Business business) async {
    if (!document.isDraft) {
      throw StateError('Only drafts can be issued.');
    }
    if (document.type == DocumentType.creditNote) {
      await _checkCredit(withTotals(document, business));
    }
    final financialYear = FinancialYear.of(document.issueDate);
    final prefix = DocumentNumbering.prefixFor(
      document.type,
      business.numbering,
    );
    final number = DocumentNumbering.next(
      await _numbers(document.type),
      prefix: prefix,
      financialYear: financialYear,
      digits: business.numbering.digits,
    );
    return save(
      document.copyWith(
        number: number,
        financialYear: financialYear,
        status: DocumentStatus.issued,
      ),
      business,
    );
  }

  /// Cancels an issued document. It keeps its number, so the series stays
  /// consecutive.
  Future<Document> voidDocument(Document document, Business business) =>
      save(document.copyWith(status: DocumentStatus.voided), business);

  Future<Document> setStatus(
    Document document,
    DocumentStatus status,
    Business business,
  ) => save(document.copyWith(status: status), business);

  /// Deletes a draft. Issued documents are voided instead.
  Future<void> deleteDraft(Document document) async {
    if (!document.isDraft) {
      throw StateError('Issued documents are voided, not deleted.');
    }
    await _documents.delete(document.id);
  }

  /// A new draft with the same customer, lines, notes and terms, dated today.
  Document duplicate(Document source, Business business, {DocumentType? as}) {
    final type = as ?? source.type;
    final today = Json.dateOnly(_clock());
    return Document(
      id: _newId(),
      type: type,
      issueDate: today,
      dueDate: type == DocumentType.creditNote
          ? null
          : today.add(Duration(days: business.defaultDueDays)),
      customerId: source.customerId,
      party: source.party,
      placeOfSupply: source.placeOfSupply,
      reverseCharge: source.reverseCharge,
      pricesIncludeTax: source.pricesIncludeTax,
      lines: [
        for (final line in source.lines)
          DocumentLine(
            id: _newId(),
            itemId: line.itemId,
            description: line.description,
            hsnSac: line.hsnSac,
            quantity: line.quantity,
            unit: line.unit,
            ratePaise: line.ratePaise,
            discountBp: line.discountBp,
            gstRateBp: line.gstRateBp,
          ),
      ],
      notes: source.notes,
      terms: source.terms,
      templateId: source.templateId,
      createdAt: _clock(),
      totalPaise: source.totalPaise,
    );
  }

  /// A draft credit note against [invoice]: same customer, place of supply
  /// and lines, to be cut down to what is being credited.
  Document creditNoteFor(Document invoice, Business business) {
    final copy = duplicate(invoice, business, as: DocumentType.creditNote);
    return Document(
      id: copy.id,
      type: DocumentType.creditNote,
      issueDate: copy.issueDate,
      customerId: invoice.customerId,
      party: invoice.party,
      placeOfSupply: invoice.placeOfSupply,
      reverseCharge: invoice.reverseCharge,
      pricesIncludeTax: invoice.pricesIncludeTax,
      lines: copy.lines,
      templateId: invoice.templateId,
      relatedId: invoice.id,
      createdAt: copy.createdAt,
    );
  }

  Future<void> _checkCredit(Document creditNote) async {
    final invoiceId = creditNote.relatedId;
    final invoice = invoiceId == null ? null : await byId(invoiceId);
    if (invoice == null) {
      throw const IssueRejected(
        'A credit note must be against one of your invoices.',
      );
    }
    if (invoice.status != DocumentStatus.issued) {
      throw IssueRejected(
        'Invoice ${invoice.number ?? ''} is not issued, so it cannot be '
        'credited.',
      );
    }
    final left = invoice.totalPaise - await creditedFor(invoice.id);
    if (creditNote.totalPaise > left) {
      throw IssueRejected(
        'That is more than the ${Money.format(left < 0 ? 0 : left)} left to '
        'credit on ${invoice.number}.',
      );
    }
  }

  @override
  Future<int> creditedFor(String invoiceId) async {
    var credited = 0;
    for (final note in await _documents.find(
      where:
          'type = ${Sql.value(DocumentType.creditNote.name)} '
          'AND status = ${Sql.value(DocumentStatus.issued.name)} '
          'AND related_id = ${Sql.value(invoiceId)}',
    )) {
      credited += note.totalPaise;
    }
    return credited;
  }

  @override
  Future<Map<String, int>> creditedByInvoice() async {
    final credited = <String, int>{};
    for (final note in await list(
      type: DocumentType.creditNote,
      statuses: {DocumentStatus.issued},
    )) {
      final invoiceId = note.relatedId;
      if (invoiceId == null) continue;
      credited.update(
        invoiceId,
        (sum) => sum + note.totalPaise,
        ifAbsent: () => note.totalPaise,
      );
    }
    return credited;
  }

  /// Credit notes against [invoiceId], newest first.
  Future<List<Document>> creditNotesFor(String invoiceId) async => [
    for (final note in await list(type: DocumentType.creditNote))
      if (note.relatedId == invoiceId) note,
  ];

  /// Turns an issued or accepted quote into a draft invoice with the same
  /// lines, and marks the quote as invoiced. Returns the invoice.
  Future<Document> convertQuote(Document quote, Business business) async {
    if (quote.type != DocumentType.quote ||
        !{
          DocumentStatus.issued,
          DocumentStatus.accepted,
        }.contains(quote.status)) {
      throw StateError('Only issued or accepted quotes can be invoiced.');
    }
    final copy = duplicate(quote, business, as: DocumentType.invoice);
    final invoice = await save(
      copy.copyWith(relatedId: quote.id, notes: business.defaultNotes),
      business,
    );
    await save(
      quote.copyWith(status: DocumentStatus.converted, relatedId: invoice.id),
      business,
    );
    return invoice;
  }

  /// Numbers used by more than one document of [type]. Happens only when
  /// two devices issue offline at the same time; the user renumbers one.
  Future<Set<String>> clashingNumbers(DocumentType type) async {
    final seen = <String>{};
    final clashes = <String>{};
    for (final number in await _numbers(type)) {
      if (!seen.add(number)) clashes.add(number);
    }
    return clashes;
  }

  Future<List<String>> _numbers(DocumentType type) async {
    final documents = await _documents.find(
      where: 'type = ${Sql.value(type.name)} AND number IS NOT NULL',
    );
    return [for (final document in documents) document.number!];
  }

  static DocumentTotals totalsFor(Document document, Business business) =>
      GstCalculator.compute(
        document.lines,
        mode: GstCalculator.modeFor(
          chargesGst: business.registration.chargesGst,
          supplierStateCode: business.stateCode,
          placeOfSupply: document.placeOfSupply,
        ),
        pricesIncludeTax: document.pricesIncludeTax,
        reverseCharge: document.reverseCharge,
      );

  static Document withTotals(Document document, Business business) =>
      document.copyWith(totalPaise: totalsFor(document, business).grandTotal);
}
