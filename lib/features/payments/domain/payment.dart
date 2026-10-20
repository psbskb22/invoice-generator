import 'package:equatable/equatable.dart';

import '../../../core/data/json.dart';

enum PaymentMethod {
  upi('UPI'),
  bankTransfer('Bank transfer'),
  cash('Cash'),
  card('Card'),
  cheque('Cheque'),
  other('Other');

  const PaymentMethod(this.label);
  final String label;
}

/// Money received against an invoice. Each payment gets a receipt.
class Payment extends Equatable {
  const Payment({
    required this.id,
    required this.documentId,
    required this.date,
    required this.amountPaise,
    required this.createdAt,
    this.customerId,
    this.method = PaymentMethod.upi,
    this.reference,
    this.notes,
    this.receiptNumber,
  });

  final String id;

  /// The invoice this pays (fully or in part).
  final String documentId;
  final String? customerId;
  final DateTime date;
  final int amountPaise;
  final PaymentMethod method;

  /// UPI transaction ID, cheque number, bank reference…
  final String? reference;
  final String? notes;
  final String? receiptNumber;
  final DateTime createdAt;

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
    id: json['id'] as String,
    documentId: json['documentId'] as String,
    customerId: json['customerId'] as String?,
    date: Json.parseDay(json['date'] as String),
    amountPaise: json['amountPaise'] as int,
    method: PaymentMethod.values.byName(json['method'] as String? ?? 'upi'),
    reference: json['reference'] as String?,
    notes: json['notes'] as String?,
    receiptNumber: json['receiptNumber'] as String?,
    createdAt: Json.parseMoment(json['createdAt']),
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'documentId': documentId,
    'customerId': customerId,
    'date': Json.day(date),
    'amountPaise': amountPaise,
    'method': method.name,
    'reference': reference,
    'notes': notes,
    'receiptNumber': receiptNumber,
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    documentId,
    customerId,
    date,
    amountPaise,
    method,
    reference,
    notes,
    receiptNumber,
    createdAt,
  ];
}
