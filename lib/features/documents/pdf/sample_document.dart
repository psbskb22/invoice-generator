import '../../../core/data/address.dart';
import '../../../core/data/json.dart';
import '../../../core/gst/financial_year.dart';
import '../../business/domain/business.dart';
import '../domain/document.dart';
import '../domain/document_numbering.dart';

/// A made-up invoice from [business], for previewing templates in settings.
Document sampleInvoice(Business business, {DateTime? today}) {
  final date = Json.dateOnly(today ?? DateTime.now());
  final financialYear = FinancialYear.of(date);
  return Document(
    id: 'sample',
    type: DocumentType.invoice,
    number: DocumentNumbering.format(
      business.numbering.invoicePrefix,
      financialYear,
      1,
      business.numbering.digits,
    ),
    financialYear: financialYear,
    issueDate: date,
    dueDate: date.add(Duration(days: business.defaultDueDays)),
    party: Party(
      name: 'Sample Customer Pvt Ltd',
      address: Address(
        line1: '12, MG Road',
        city: business.address.city ?? 'Bengaluru',
        stateCode: business.stateCode,
      ),
    ),
    placeOfSupply: business.stateCode,
    status: DocumentStatus.issued,
    lines: const [
      DocumentLine(
        id: '1',
        description: 'Website design and development',
        hsnSac: '998314',
        unit: 'OTH',
        ratePaise: 4500000,
        gstRateBp: 1800,
      ),
      DocumentLine(
        id: '2',
        description: 'Hosting and maintenance (monthly)',
        hsnSac: '998315',
        quantity: 12,
        unit: 'OTH',
        ratePaise: 150000,
        gstRateBp: 1800,
      ),
      DocumentLine(
        id: '3',
        description: 'Printed brochures',
        hsnSac: '4911',
        quantity: 500,
        ratePaise: 1200,
        gstRateBp: 500,
      ),
    ],
    notes: business.defaultNotes,
    terms: business.defaultTerms,
    createdAt: date,
  );
}
