import '../../../core/gst/gst_calculator.dart';
import '../../business/domain/business.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../payments/domain/invoice_balance.dart';
import '../../payments/domain/payment.dart';
import 'report_period.dart';

/// Tax amounts added up over documents. Credit notes count negative.
class TaxTotals {
  const TaxTotals({
    this.count = 0,
    this.taxable = 0,
    this.cgst = 0,
    this.sgst = 0,
    this.igst = 0,
    this.total = 0,
  });

  final int count;
  final int taxable;
  final int cgst;
  final int sgst;
  final int igst;

  /// What was billed, round-off included.
  final int total;

  int get tax => cgst + sgst + igst;

  TaxTotals operator +(TaxTotals other) => TaxTotals(
    count: count + other.count,
    taxable: taxable + other.taxable,
    cgst: cgst + other.cgst,
    sgst: sgst + other.sgst,
    igst: igst + other.igst,
    total: total + other.total,
  );

  /// [other] taken away, e.g. credit notes from invoices. The count stays
  /// this one's.
  TaxTotals operator -(TaxTotals other) => TaxTotals(
    count: count,
    taxable: taxable - other.taxable,
    cgst: cgst - other.cgst,
    sgst: sgst - other.sgst,
    igst: igst - other.igst,
    total: total - other.total,
  );
}

/// An issued invoice or credit note with its tax worked out: what every
/// report adds up.
class TaxedDocument {
  TaxedDocument(this.document, this.totals);

  final Document document;
  final DocumentTotals totals;

  bool get isCreditNote => document.type == DocumentType.creditNote;

  /// Sold to a GST-registered customer (B2B).
  bool get isRegistered => document.party?.gstin?.trim().isNotEmpty == true;

  bool get isInterState => totals.mode == TaxMode.interState;

  TaxTotals get amounts => TaxTotals(
    count: 1,
    taxable: totals.taxable,
    cgst: totals.cgst,
    sgst: totals.sgst,
    igst: totals.igst,
    total: totals.grandTotal,
  );
}

/// Everything the reports read, loaded once: issued invoices and credit
/// notes with their tax, and payments.
class ReportData {
  ReportData({
    required this.business,
    required List<Document> documents,
    required this.payments,
  }) : invoices = _taxed(documents, DocumentType.invoice, business),
       creditNotes = _taxed(documents, DocumentType.creditNote, business),
       all = {for (final document in documents) document.id: document};

  final Business business;

  /// Issued invoices; drafts and voided invoices are not sales.
  final List<TaxedDocument> invoices;

  /// Issued credit notes.
  final List<TaxedDocument> creditNotes;
  final List<Payment> payments;

  /// Every document by id, including drafts and voided ones.
  final Map<String, Document> all;

  static List<TaxedDocument> _taxed(
    List<Document> documents,
    DocumentType type,
    Business business,
  ) => [
    for (final document in documents)
      if (document.type == type && document.status == DocumentStatus.issued)
        TaxedDocument(
          document,
          DocumentRepository.totalsFor(document, business),
        ),
  ];

  Iterable<TaxedDocument> invoicesIn(ReportPeriod period) =>
      invoices.where((d) => period.contains(d.document.issueDate));

  Iterable<TaxedDocument> creditNotesIn(ReportPeriod period) =>
      creditNotes.where((d) => period.contains(d.document.issueDate));

  late final Map<String, int> _paid = () {
    final paid = <String, int>{};
    for (final payment in payments) {
      paid.update(
        payment.documentId,
        (sum) => sum + payment.amountPaise,
        ifAbsent: () => payment.amountPaise,
      );
    }
    return paid;
  }();

  late final Map<String, int> _credited = () {
    final credited = <String, int>{};
    for (final note in creditNotes) {
      final invoiceId = note.document.relatedId;
      if (invoiceId == null) continue;
      credited.update(
        invoiceId,
        (sum) => sum + note.document.totalPaise,
        ifAbsent: () => note.document.totalPaise,
      );
    }
    return credited;
  }();

  InvoiceBalance balanceOf(Document invoice) => InvoiceBalance.of(
    invoice,
    paidPaise: _paid[invoice.id] ?? 0,
    creditedPaise: _credited[invoice.id] ?? 0,
  );
}
