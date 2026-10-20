import 'package:equatable/equatable.dart';

import '../../../core/data/address.dart';
import '../../../core/data/json.dart';

enum DocumentType {
  invoice('Invoice'),
  quote('Quote'),
  creditNote('Credit note');

  const DocumentType(this.label);
  final String label;
}

/// Lifecycle of a document. Payment state (paid, partly paid, overdue) is
/// worked out from payments and the due date, not stored here.
enum DocumentStatus {
  /// Being written; has no number yet.
  draft,

  /// Numbered and sent, or ready to send.
  issued,

  /// A quote the customer accepted.
  accepted,

  /// A quote the customer turned down.
  declined,

  /// A quote turned into an invoice ([Document.relatedId] points to it).
  converted,

  /// Cancelled after issue; kept for the record and the number series.
  voided,
}

/// The customer as they were when the document was made, so old documents
/// keep printing the same details after the customer is edited.
class Party extends Equatable {
  const Party({
    required this.name,
    this.gstin,
    this.address = const Address(),
    this.shippingAddress,
    this.email,
    this.phone,
  });

  final String name;
  final String? gstin;
  final Address address;
  final Address? shippingAddress;
  final String? email;
  final String? phone;

  factory Party.fromJson(Map<String, dynamic> json) => Party(
    name: json['name'] as String,
    gstin: json['gstin'] as String?,
    address: Address.fromJson(
      json['address'] as Map<String, dynamic>? ?? const {},
    ),
    shippingAddress: switch (json['shippingAddress']) {
      final Map<String, dynamic> address => Address.fromJson(address),
      _ => null,
    },
    email: json['email'] as String?,
    phone: json['phone'] as String?,
  );

  Map<String, dynamic> toJson() => Json.compact({
    'name': name,
    'gstin': gstin,
    'address': address.toJson(),
    'shippingAddress': shippingAddress?.toJson(),
    'email': email,
    'phone': phone,
  });

  @override
  List<Object?> get props => [
    name,
    gstin,
    address,
    shippingAddress,
    email,
    phone,
  ];
}

class DocumentLine extends Equatable {
  const DocumentLine({
    required this.id,
    required this.description,
    this.itemId,
    this.hsnSac,
    this.quantity = 1,
    this.unit = 'NOS',
    this.ratePaise = 0,
    this.discountBp = 0,
    this.gstRateBp = 1800,
  });

  /// Stable key for editing and reordering.
  final String id;

  /// Catalog item the line came from, if any.
  final String? itemId;
  final String description;
  final String? hsnSac;
  final double quantity;
  final String unit;

  /// Price per unit in paise, before discount and tax (or including tax when
  /// the document's prices include tax).
  final int ratePaise;

  /// Discount in basis points (1000 = 10%).
  final int discountBp;

  /// GST rate in basis points (1800 = 18%).
  final int gstRateBp;

  factory DocumentLine.fromJson(Map<String, dynamic> json) => DocumentLine(
    id: json['id'] as String,
    itemId: json['itemId'] as String?,
    description: json['description'] as String,
    hsnSac: json['hsnSac'] as String?,
    quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
    unit: json['unit'] as String? ?? 'NOS',
    ratePaise: json['ratePaise'] as int? ?? 0,
    discountBp: json['discountBp'] as int? ?? 0,
    gstRateBp: json['gstRateBp'] as int? ?? 0,
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'itemId': itemId,
    'description': description,
    'hsnSac': hsnSac,
    'quantity': quantity,
    'unit': unit,
    'ratePaise': ratePaise,
    'discountBp': discountBp,
    'gstRateBp': gstRateBp,
  });

  @override
  List<Object?> get props => [
    id,
    itemId,
    description,
    hsnSac,
    quantity,
    unit,
    ratePaise,
    discountBp,
    gstRateBp,
  ];
}

/// An invoice, quote or credit note.
class Document extends Equatable {
  const Document({
    required this.id,
    required this.type,
    required this.issueDate,
    required this.createdAt,
    this.number,
    this.financialYear,
    this.dueDate,
    this.customerId,
    this.party,
    this.placeOfSupply,
    this.reverseCharge = false,
    this.pricesIncludeTax = false,
    this.lines = const [],
    this.notes,
    this.terms,
    this.templateId,
    this.status = DocumentStatus.draft,
    this.relatedId,
    this.recurringId,
    this.totalPaise = 0,
  });

  final String id;
  final DocumentType type;

  /// Assigned when the document is issued; `null` for drafts.
  final String? number;

  /// Financial year of [number], e.g. `2026-27`.
  final String? financialYear;
  final DateTime issueDate;
  final DateTime? dueDate;
  final String? customerId;
  final Party? party;

  /// GST state code where the supply takes place; decides CGST+SGST vs IGST.
  final String? placeOfSupply;
  final bool reverseCharge;
  final bool pricesIncludeTax;
  final List<DocumentLine> lines;
  final String? notes;
  final String? terms;

  /// PDF template; `null` uses the business default.
  final String? templateId;
  final DocumentStatus status;

  /// For a quote: the invoice it became. For a credit note: the invoice it
  /// credits. For an invoice: the quote it came from.
  final String? relatedId;
  final String? recurringId;

  /// Grand total in paise, kept in step with [lines] by the GST calculator.
  final int totalPaise;
  final DateTime createdAt;

  bool get isDraft => status == DocumentStatus.draft;

  Document copyWith({
    String? number,
    String? financialYear,
    DateTime? issueDate,
    DateTime? dueDate,
    String? customerId,
    Party? party,
    String? placeOfSupply,
    bool? reverseCharge,
    bool? pricesIncludeTax,
    List<DocumentLine>? lines,
    String? notes,
    String? terms,
    String? templateId,
    DocumentStatus? status,
    String? relatedId,
    String? recurringId,
    int? totalPaise,
    bool clearDueDate = false,
    bool clearParty = false,
  }) {
    return Document(
      id: id,
      type: type,
      createdAt: createdAt,
      number: number ?? this.number,
      financialYear: financialYear ?? this.financialYear,
      issueDate: issueDate ?? this.issueDate,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
      customerId: clearParty ? null : customerId ?? this.customerId,
      party: clearParty ? null : party ?? this.party,
      placeOfSupply: placeOfSupply ?? this.placeOfSupply,
      reverseCharge: reverseCharge ?? this.reverseCharge,
      pricesIncludeTax: pricesIncludeTax ?? this.pricesIncludeTax,
      lines: lines ?? this.lines,
      notes: notes ?? this.notes,
      terms: terms ?? this.terms,
      templateId: templateId ?? this.templateId,
      status: status ?? this.status,
      relatedId: relatedId ?? this.relatedId,
      recurringId: recurringId ?? this.recurringId,
      totalPaise: totalPaise ?? this.totalPaise,
    );
  }

  factory Document.fromJson(Map<String, dynamic> json) => Document(
    id: json['id'] as String,
    type: DocumentType.values.byName(json['type'] as String),
    number: json['number'] as String?,
    financialYear: json['financialYear'] as String?,
    issueDate: Json.parseDay(json['issueDate'] as String),
    dueDate: Json.parseDayOrNull(json['dueDate']),
    customerId: json['customerId'] as String?,
    party: switch (json['party']) {
      final Map<String, dynamic> party => Party.fromJson(party),
      _ => null,
    },
    placeOfSupply: json['placeOfSupply'] as String?,
    reverseCharge: json['reverseCharge'] as bool? ?? false,
    pricesIncludeTax: json['pricesIncludeTax'] as bool? ?? false,
    lines: [
      for (final line in json['lines'] as List? ?? const [])
        DocumentLine.fromJson(line as Map<String, dynamic>),
    ],
    notes: json['notes'] as String?,
    terms: json['terms'] as String?,
    templateId: json['templateId'] as String?,
    status: DocumentStatus.values.byName(json['status'] as String? ?? 'draft'),
    relatedId: json['relatedId'] as String?,
    recurringId: json['recurringId'] as String?,
    totalPaise: json['totalPaise'] as int? ?? 0,
    createdAt: Json.parseMoment(json['createdAt']),
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'type': type.name,
    'number': number,
    'financialYear': financialYear,
    'issueDate': Json.day(issueDate),
    'dueDate': dueDate == null ? null : Json.day(dueDate!),
    'customerId': customerId,
    'party': party?.toJson(),
    'placeOfSupply': placeOfSupply,
    'reverseCharge': reverseCharge,
    'pricesIncludeTax': pricesIncludeTax,
    'lines': [for (final line in lines) line.toJson()],
    'notes': notes,
    'terms': terms,
    'templateId': templateId,
    'status': status.name,
    'relatedId': relatedId,
    'recurringId': recurringId,
    'totalPaise': totalPaise,
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    type,
    number,
    financialYear,
    issueDate,
    dueDate,
    customerId,
    party,
    placeOfSupply,
    reverseCharge,
    pricesIncludeTax,
    lines,
    notes,
    terms,
    templateId,
    status,
    relatedId,
    recurringId,
    totalPaise,
    createdAt,
  ];
}
