import 'package:equatable/equatable.dart';

class InvoiceItemEntity extends Equatable {
  final String description;
  final double quantity;
  final double rate;
  final double? discount;
  final double? taxPercent;

  const InvoiceItemEntity({
    required this.description,
    required this.quantity,
    required this.rate,
    this.discount,
    this.taxPercent,
  });

  double get subtotal => quantity * rate;
  double get discountAmount => (discount ?? 0) * subtotal / 100;
  double get taxableAmount => subtotal - discountAmount;
  double get taxAmount => (taxPercent ?? 0) * taxableAmount / 100;
  double get total => taxableAmount + taxAmount;

  @override
  List<Object?> get props => [
    description,
    quantity,
    rate,
    discount,
    taxPercent,
  ];
}

class InvoiceEntity extends Equatable {
  final String id;
  final String userId;
  final String companyId;
  final String invoiceNumber;
  final DateTime invoiceDate;
  final DateTime? dueDate;
  final String customerName;
  final String? customerEmail;
  final String? customerPhone;
  final String? customerAddress;
  final String? customerGstNumber;
  final List<InvoiceItemEntity> items;
  final double? additionalDiscount;
  final String? notes;
  final String? termsAndConditions;
  final String status; // draft, pending, paid, overdue, cancelled
  final DateTime createdAt;
  final DateTime updatedAt;

  const InvoiceEntity({
    required this.id,
    required this.userId,
    required this.companyId,
    required this.invoiceNumber,
    required this.invoiceDate,
    this.dueDate,
    required this.customerName,
    this.customerEmail,
    this.customerPhone,
    this.customerAddress,
    this.customerGstNumber,
    required this.items,
    this.additionalDiscount,
    this.notes,
    this.termsAndConditions,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.subtotal);
  double get totalDiscount =>
      items.fold(0.0, (sum, item) => sum + item.discountAmount) +
      (additionalDiscount ?? 0);
  double get totalTax => items.fold(0.0, (sum, item) => sum + item.taxAmount);
  double get grandTotal => subtotal - totalDiscount + totalTax;

  @override
  List<Object?> get props => [
    id,
    userId,
    companyId,
    invoiceNumber,
    invoiceDate,
    dueDate,
    customerName,
    customerEmail,
    customerPhone,
    customerAddress,
    customerGstNumber,
    items,
    additionalDiscount,
    notes,
    termsAndConditions,
    status,
    createdAt,
    updatedAt,
  ];
}
