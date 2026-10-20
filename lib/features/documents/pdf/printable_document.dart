import '../../../core/format/amount_in_words.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/gst_calculator.dart';
import '../../../core/gst/gst_rates.dart';
import '../../../core/gst/indian_state.dart';
import '../../../core/payments/upi.dart';
import '../../business/domain/business.dart';
import '../data/document_repository.dart';
import '../domain/document.dart';
import '../presentation/document_routes.dart';
import 'pdf_template.dart';

/// One row of the totals block.
class TotalRow {
  const TotalRow(
    this.label,
    this.paise, {
    this.emphasis = false,
    this.bold = false,
  });

  final String label;
  final int paise;

  /// The document total, set apart from the rows above it.
  final bool emphasis;

  /// Printed in bold without setting it apart: the balance due.
  final bool bold;

  String get amount => Money.format(paise);
}

/// One line of the items table, ready to print.
class PrintableLine {
  const PrintableLine({
    required this.index,
    required this.description,
    required this.hsnSac,
    required this.quantity,
    required this.rate,
    required this.discount,
    required this.gstRate,
    required this.amount,
  });

  final int index;
  final String description;
  final String hsnSac;

  /// `2 NOS`.
  final String quantity;
  final String rate;
  final String discount;
  final String gstRate;
  final String amount;
}

/// One rate of the tax summary, as printed.
class PrintableTaxRow {
  const PrintableTaxRow({
    required this.rate,
    required this.halfRate,
    required this.taxable,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.total,
  });

  /// `18%`.
  final String rate;

  /// `9%`, the CGST and the SGST rate.
  final String halfRate;
  final String taxable;
  final String cgst;
  final String sgst;
  final String igst;
  final String total;
}

/// Everything a PDF template prints for a document, worked out once: the
/// title GST law asks for, which columns apply, the totals, the UPI link.
///
/// Templates only lay this out, so what a document says is the same in
/// every template and is tested here rather than in rendered PDFs.
class PrintableDocument {
  PrintableDocument._({
    required this.document,
    required this.business,
    required this.totals,
    required this.template,
    required this.paidPaise,
    required this.creditedPaise,
    required this.related,
  });

  /// [paidPaise] and [creditedPaise] are what has been paid and credited
  /// against an invoice so far; the rest goes into the UPI QR code.
  /// [related] is the invoice a credit note is against.
  factory PrintableDocument.of(
    Document document,
    Business business, {
    int paidPaise = 0,
    int creditedPaise = 0,
    Document? related,
    PdfTemplate? template,
  }) {
    final totals = DocumentRepository.totalsFor(document, business);
    return PrintableDocument._(
      document: document,
      business: business,
      totals: totals,
      template:
          template ??
          PdfTemplate.byId(document.templateId ?? business.templateId),
      paidPaise: paidPaise,
      creditedPaise: creditedPaise,
      related: related,
    );
  }

  final Document document;
  final Business business;
  final DocumentTotals totals;
  final PdfTemplate template;
  final int paidPaise;
  final int creditedPaise;
  final Document? related;

  /// What is left to pay.
  int get amountDuePaise {
    final left = totals.grandTotal - paidPaise - creditedPaise;
    return left > 0 ? left : 0;
  }

  bool get _isPaid =>
      _isInvoice &&
      document.status == DocumentStatus.issued &&
      paidPaise > 0 &&
      amountDuePaise == 0;

  bool get _isInvoice => document.type == DocumentType.invoice;

  /// Whether GST is charged at all. Bills of supply show no tax.
  bool get showTax => totals.mode != TaxMode.none;

  bool get showHsn =>
      document.lines.any((line) => line.hsnSac?.trim().isNotEmpty == true);

  bool get showDiscount => document.lines.any((line) => line.discountBp > 0);

  /// The heading GST rules require: a registered business issues a tax
  /// invoice, a composition dealer a bill of supply.
  String get title => switch (document.type) {
    DocumentType.invoice => switch (business.registration) {
      GstRegistration.regular => 'Tax Invoice',
      GstRegistration.composition => 'Bill of Supply',
      GstRegistration.unregistered => 'Invoice',
    },
    DocumentType.quote => 'Quotation',
    DocumentType.creditNote => 'Credit Note',
  };

  String get numberLabel => switch (document.type) {
    DocumentType.invoice =>
      business.registration == GstRegistration.composition
          ? 'Bill no.'
          : 'Invoice no.',
    DocumentType.quote => 'Quotation no.',
    DocumentType.creditNote => 'Credit note no.',
  };

  String get number => document.number ?? 'Draft';

  /// Printed diagonally behind drafts, voided and paid invoices.
  String? get watermark => switch (document.status) {
    DocumentStatus.draft => 'DRAFT',
    DocumentStatus.voided => 'VOID',
    _ => _isPaid ? 'PAID' : null,
  };

  /// ARGB tint for [watermark]: grey, red for VOID, green for PAID.
  int get watermarkColor => switch (watermark) {
    'VOID' => 0xFFFDE2E2,
    'PAID' => 0xFFDCF3E3,
    _ => 0xFFEDEEF1,
  };

  /// SGST, or UTGST for supplies within a union territory without a
  /// legislature.
  String get stateTaxLabel =>
      IndianState.byCode(document.placeOfSupply)?.stateTaxLabel ?? 'SGST';

  /// Number, dates, place of supply and reverse charge, as label and value.
  List<(String, String)> get facts {
    final placeOfSupply = IndianState.byCode(document.placeOfSupply);
    return [
      (numberLabel, number),
      ('Date', Dates.medium(document.issueDate)),
      if (document.dueDate != null)
        (document.type.dueLabel, Dates.medium(document.dueDate!)),
      if (showTax && placeOfSupply != null)
        ('Place of supply', '${placeOfSupply.name} (${placeOfSupply.code})'),
      if (showTax && _isInvoice)
        ('Reverse charge', document.reverseCharge ? 'Yes' : 'No'),
      // GST requires a credit note to name the invoice it adjusts.
      if (document.type == DocumentType.creditNote && related != null)
        (
          'Against invoice',
          '${related!.number ?? 'draft'} dated '
              '${Dates.medium(related!.issueDate)}',
        ),
    ];
  }

  String get rateHeader =>
      document.pricesIncludeTax && showTax ? 'Rate incl. GST' : 'Rate';

  String get amountHeader => !showTax
      ? 'Amount'
      : document.pricesIncludeTax
      ? 'Amount incl. GST'
      : 'Taxable value';

  List<PrintableLine> get lines => [
    for (var i = 0; i < document.lines.length; i++)
      PrintableLine(
        index: i + 1,
        description: document.lines[i].description,
        hsnSac: document.lines[i].hsnSac?.trim() ?? '',
        quantity:
            '${formatQuantity(document.lines[i].quantity)} ${document.lines[i].unit}',
        rate: Money.plain(document.lines[i].ratePaise),
        discount: document.lines[i].discountBp > 0
            ? GstRates.label(document.lines[i].discountBp)
            : '',
        gstRate: GstRates.label(document.lines[i].gstRateBp),
        amount: Money.plain(
          document.pricesIncludeTax
              ? totals.lines[i].total
              : totals.lines[i].taxable,
        ),
      ),
  ];

  /// Tax per rate. Empty for bills of supply.
  List<PrintableTaxRow> get taxRows => [
    if (showTax)
      for (final rate in totals.byRate)
        if (rate.taxable != 0)
          PrintableTaxRow(
            rate: GstRates.label(rate.gstRateBp),
            halfRate: halfRateLabel(rate.gstRateBp),
            taxable: Money.plain(rate.taxable),
            cgst: Money.plain(rate.cgst),
            sgst: Money.plain(rate.sgst),
            igst: Money.plain(rate.igst),
            total: Money.plain(rate.tax),
          ),
  ];

  String get taxTotal => Money.plain(totals.tax);

  List<TotalRow> get totalRows => [
    if (totals.discount > 0) ...[
      TotalRow(
        totals.pricesIncludeTax ? 'Subtotal incl. GST' : 'Subtotal',
        totals.gross,
      ),
      TotalRow('Discount', -totals.discount),
    ],
    TotalRow(showTax ? 'Taxable value' : 'Amount', totals.taxable),
    if (totals.mode == TaxMode.intraState) ...[
      TotalRow('CGST', totals.cgst),
      TotalRow(stateTaxLabel, totals.sgst),
    ],
    if (totals.mode == TaxMode.interState) TotalRow('IGST', totals.igst),
    if (totals.roundOff != 0) TotalRow('Round off', totals.roundOff),
    TotalRow('Total', totals.grandTotal, emphasis: true),
    if (_isInvoice && creditedPaise > 0)
      TotalRow('Credit notes', -creditedPaise),
    if (_isInvoice && paidPaise > 0) TotalRow('Paid', -paidPaise),
    if (_isInvoice && paidPaise + creditedPaise > 0)
      TotalRow('Balance due', amountDuePaise, bold: true),
  ];

  String get amountInWords => AmountInWords.rupees(totals.grandTotal);

  /// Statements the law asks for on this kind of document.
  List<String> get declarations => [
    if (business.registration == GstRegistration.composition)
      'Composition taxable person, not eligible to collect tax on supplies.',
    if (totals.reverseCharge && totals.tax > 0)
      'Tax of ${Money.format(totals.tax)} is payable by the recipient on '
          'reverse charge.',
  ];

  /// Payment details print on invoices that still have something to pay.
  bool get _takesPayment =>
      _isInvoice &&
      document.status != DocumentStatus.voided &&
      amountDuePaise > 0;

  /// The `upi://pay` link for the QR code, or `null` without a UPI ID.
  String? get upiLink {
    final upiId = business.upiId?.trim() ?? '';
    if (!_takesPayment || upiId.isEmpty) return null;
    return Upi.payLink(
      upiId: upiId,
      payeeName: business.displayName,
      amountPaise: amountDuePaise,
      note: document.number,
    );
  }

  String get amountDue => Money.format(amountDuePaise);

  /// Bank transfer details as label and value, or empty.
  List<(String, String)> get bankDetails {
    final bank = business.bank;
    if (!_takesPayment || bank.isEmpty) return const [];
    return [
      if (bank.accountName?.isNotEmpty == true)
        ('Account name', bank.accountName!),
      ('Account no.', bank.accountNumber!),
      if (bank.ifsc?.isNotEmpty == true) ('IFSC', bank.ifsc!),
      if (bank.bankName?.isNotEmpty == true)
        (
          'Bank',
          [
            bank.bankName!,
            if (bank.branch?.isNotEmpty == true) bank.branch!,
          ].join(', '),
        ),
    ];
  }

  /// Supplier details under the business name: legal name and address,
  /// then [supplierDetails].
  List<String> get supplierLines => [...supplierAddress, ...supplierDetails];

  List<String> get supplierAddress => [
    if (business.tradeName?.isNotEmpty == true &&
        business.tradeName != business.legalName)
      business.legalName,
    ...business.address.lines,
  ];

  /// GSTIN, PAN and contact details.
  List<String> get supplierDetails => [
    if (business.gstin?.isNotEmpty == true) 'GSTIN ${business.gstin}',
    if (business.pan?.isNotEmpty == true) 'PAN ${business.pan}',
    [
      if (business.phone?.isNotEmpty == true) business.phone!,
      if (business.email?.isNotEmpty == true) business.email!,
      if (business.website?.isNotEmpty == true) business.website!,
    ].join(' · '),
  ].where((line) => line.isNotEmpty).toList();

  /// Recipient details under their name: address, then [billToDetails].
  List<String> get billToLines => [
    ...?document.party?.address.lines,
    ...billToDetails,
  ];

  /// The recipient's GSTIN, state code and contact details.
  List<String> get billToDetails {
    final party = document.party;
    if (party == null) return const [];
    final state = party.address.state;
    return [
      if (party.gstin?.isNotEmpty == true) 'GSTIN ${party.gstin}',
      if (showTax && state != null) 'State code ${state.code}',
      [
        if (party.phone?.isNotEmpty == true) party.phone!,
        if (party.email?.isNotEmpty == true) party.email!,
      ].join(' · '),
    ].where((line) => line.isNotEmpty).toList();
  }

  /// The delivery address when it differs from the billing one.
  List<String>? get shipToLines {
    final shipping = document.party?.shippingAddress;
    if (shipping == null ||
        shipping.isEmpty ||
        shipping == document.party?.address) {
      return null;
    }
    return shipping.lines;
  }

  /// `INV-2026-27-0001.pdf`; drafts are named by type.
  String get fileName {
    final number = document.number;
    final name = number == null
        ? '${document.type.label.replaceAll(' ', '-')}-draft'
        : number.replaceAll(RegExp(r'[/\\:*?"<>|]'), '-');
    return '$name.pdf';
  }

  /// `INV/2026-27/0001` or `Draft invoice`, for print job names.
  String get jobName =>
      document.number ?? 'Draft ${document.type.label.toLowerCase()}';
}

/// The CGST (and SGST) rate for a GST rate: half of it, so `9%` for 18%
/// and `0.125%` for 0.25%.
String halfRateLabel(int gstRateBp) =>
    '${_trimmed((gstRateBp / 200).toStringAsFixed(3))}%';

/// `2`, `2.5`, `0.125`: up to three decimals, no trailing zeros.
String formatQuantity(double quantity) {
  if (quantity == quantity.roundToDouble()) return quantity.toStringAsFixed(0);
  return _trimmed(quantity.toStringAsFixed(3));
}

String _trimmed(String decimal) => decimal.contains('.')
    ? decimal.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
    : decimal;
