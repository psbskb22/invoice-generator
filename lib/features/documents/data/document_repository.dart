import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/json.dart';
import '../../../core/data/local_store.dart';
import '../../../core/database/sql.dart';
import '../../../core/gst/financial_year.dart';
import '../../../core/gst/gst_calculator.dart';
import '../../business/domain/business.dart';
import '../../customers/domain/customer.dart';
import '../domain/document.dart';
import '../domain/document_numbering.dart';

/// Invoices, quotes and credit notes: drafts, issuing, numbering, totals.
class DocumentRepository {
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
  /// issued. Drafts only.
  Future<Document> issue(Document document, Business business) async {
    if (!document.isDraft) {
      throw StateError('Only drafts can be issued.');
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
