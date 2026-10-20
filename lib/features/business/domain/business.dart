import 'package:equatable/equatable.dart';

import '../../../core/data/address.dart';
import '../../../core/data/json.dart';

/// How the business is registered under GST.
enum GstRegistration {
  /// Charges GST and issues tax invoices.
  regular,

  /// Composition scheme: issues bills of supply, no GST charged.
  composition,

  /// Not registered: issues bills of supply, no GST charged.
  unregistered;

  bool get chargesGst => this == regular;
}

class BankDetails extends Equatable {
  const BankDetails({
    this.accountName,
    this.accountNumber,
    this.ifsc,
    this.bankName,
    this.branch,
  });

  final String? accountName;
  final String? accountNumber;
  final String? ifsc;
  final String? bankName;
  final String? branch;

  bool get isEmpty => accountNumber == null || accountNumber!.isEmpty;

  factory BankDetails.fromJson(Map<String, dynamic> json) => BankDetails(
    accountName: json['accountName'] as String?,
    accountNumber: json['accountNumber'] as String?,
    ifsc: json['ifsc'] as String?,
    bankName: json['bankName'] as String?,
    branch: json['branch'] as String?,
  );

  Map<String, dynamic> toJson() => Json.compact({
    'accountName': accountName,
    'accountNumber': accountNumber,
    'ifsc': ifsc,
    'bankName': bankName,
    'branch': branch,
  });

  @override
  List<Object?> get props => [
    accountName,
    accountNumber,
    ifsc,
    bankName,
    branch,
  ];
}

/// Prefixes for each document series, e.g. `INV/2026-27/0001`.
class NumberingSettings extends Equatable {
  const NumberingSettings({
    this.invoicePrefix = 'INV',
    this.quotePrefix = 'QT',
    this.creditNotePrefix = 'CN',
    this.receiptPrefix = 'RC',
    this.digits = 4,
  });

  final String invoicePrefix;
  final String quotePrefix;
  final String creditNotePrefix;
  final String receiptPrefix;

  /// Zero-padded width of the running number.
  final int digits;

  factory NumberingSettings.fromJson(Map<String, dynamic> json) =>
      NumberingSettings(
        invoicePrefix: json['invoicePrefix'] as String? ?? 'INV',
        quotePrefix: json['quotePrefix'] as String? ?? 'QT',
        creditNotePrefix: json['creditNotePrefix'] as String? ?? 'CN',
        receiptPrefix: json['receiptPrefix'] as String? ?? 'RC',
        digits: json['digits'] as int? ?? 4,
      );

  Map<String, dynamic> toJson() => {
    'invoicePrefix': invoicePrefix,
    'quotePrefix': quotePrefix,
    'creditNotePrefix': creditNotePrefix,
    'receiptPrefix': receiptPrefix,
    'digits': digits,
  };

  @override
  List<Object?> get props => [
    invoicePrefix,
    quotePrefix,
    creditNotePrefix,
    receiptPrefix,
    digits,
  ];
}

/// The business that issues documents. One per account in v1.
class Business extends Equatable {
  const Business({
    required this.id,
    required this.ownerUid,
    required this.legalName,
    required this.stateCode,
    required this.createdAt,
    this.tradeName,
    this.gstin,
    this.registration = GstRegistration.regular,
    this.pan,
    this.address = const Address(),
    this.phone,
    this.email,
    this.website,
    this.logoPath,
    this.signaturePath,
    this.bank = const BankDetails(),
    this.upiId,
    this.defaultDueDays = 15,
    this.defaultNotes,
    this.defaultTerms,
    this.templateId = 'classic',
    this.accentColor,
    this.numbering = const NumberingSettings(),
  });

  final String id;
  final String ownerUid;
  final String legalName;

  /// Brand name shown on documents instead of [legalName], if set.
  final String? tradeName;
  final String? gstin;
  final GstRegistration registration;

  /// GST state code of the place of business; decides CGST+SGST vs IGST.
  final String stateCode;
  final String? pan;
  final Address address;
  final String? phone;
  final String? email;
  final String? website;

  /// Storage paths, cached locally for offline PDFs.
  final String? logoPath;
  final String? signaturePath;
  final BankDetails bank;
  final String? upiId;
  final int defaultDueDays;
  final String? defaultNotes;
  final String? defaultTerms;
  final String templateId;

  /// ARGB colour for PDF headings; `null` uses the template's own.
  final int? accentColor;
  final NumberingSettings numbering;
  final DateTime createdAt;

  String get displayName =>
      tradeName?.isNotEmpty == true ? tradeName! : legalName;

  factory Business.fromJson(Map<String, dynamic> json) => Business(
    id: json['id'] as String,
    ownerUid: json['ownerUid'] as String,
    legalName: json['legalName'] as String,
    tradeName: json['tradeName'] as String?,
    gstin: json['gstin'] as String?,
    registration: GstRegistration.values.byName(
      json['registration'] as String? ?? 'regular',
    ),
    stateCode: json['stateCode'] as String,
    pan: json['pan'] as String?,
    address: Address.fromJson(
      json['address'] as Map<String, dynamic>? ?? const {},
    ),
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    website: json['website'] as String?,
    logoPath: json['logoPath'] as String?,
    signaturePath: json['signaturePath'] as String?,
    bank: BankDetails.fromJson(
      json['bank'] as Map<String, dynamic>? ?? const {},
    ),
    upiId: json['upiId'] as String?,
    defaultDueDays: json['defaultDueDays'] as int? ?? 15,
    defaultNotes: json['defaultNotes'] as String?,
    defaultTerms: json['defaultTerms'] as String?,
    templateId: json['templateId'] as String? ?? 'classic',
    accentColor: json['accentColor'] as int?,
    numbering: NumberingSettings.fromJson(
      json['numbering'] as Map<String, dynamic>? ?? const {},
    ),
    createdAt: Json.parseMoment(json['createdAt']),
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'ownerUid': ownerUid,
    'legalName': legalName,
    'tradeName': tradeName,
    'gstin': gstin,
    'registration': registration.name,
    'stateCode': stateCode,
    'pan': pan,
    'address': address.toJson(),
    'phone': phone,
    'email': email,
    'website': website,
    'logoPath': logoPath,
    'signaturePath': signaturePath,
    'bank': bank.toJson(),
    'upiId': upiId,
    'defaultDueDays': defaultDueDays,
    'defaultNotes': defaultNotes,
    'defaultTerms': defaultTerms,
    'templateId': templateId,
    'accentColor': accentColor,
    'numbering': numbering.toJson(),
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    ownerUid,
    legalName,
    tradeName,
    gstin,
    registration,
    stateCode,
    pan,
    address,
    phone,
    email,
    website,
    logoPath,
    signaturePath,
    bank,
    upiId,
    defaultDueDays,
    defaultNotes,
    defaultTerms,
    templateId,
    accentColor,
    numbering,
    createdAt,
  ];
}
