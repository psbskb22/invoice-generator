import '../../domain/entities/invoice_entity.dart';

class InvoiceItemModel extends InvoiceItemEntity {
  const InvoiceItemModel({
    required super.description,
    required super.quantity,
    required super.rate,
    super.discount,
    super.taxPercent,
  });

  factory InvoiceItemModel.fromJson(Map<String, dynamic> json) {
    return InvoiceItemModel(
      description: json['description'] as String,
      quantity: (json['quantity'] as num).toDouble(),
      rate: (json['rate'] as num).toDouble(),
      discount: json['discount'] != null
          ? (json['discount'] as num).toDouble()
          : null,
      taxPercent: json['taxPercent'] != null
          ? (json['taxPercent'] as num).toDouble()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'description': description,
      'quantity': quantity,
      'rate': rate,
      'discount': discount,
      'taxPercent': taxPercent,
    };
  }
}

class InvoiceModel extends InvoiceEntity {
  const InvoiceModel({
    required super.id,
    required super.userId,
    required super.companyId,
    required super.invoiceNumber,
    required super.invoiceDate,
    super.dueDate,
    required super.customerName,
    super.customerEmail,
    super.customerPhone,
    super.customerAddress,
    super.customerGstNumber,
    required super.items,
    super.additionalDiscount,
    super.notes,
    super.termsAndConditions,
    required super.status,
    required super.createdAt,
    required super.updatedAt,
  });

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    return InvoiceModel(
      id: json['id'] as String,
      userId: json['userId'] as String,
      companyId: json['companyId'] as String,
      invoiceNumber: json['invoiceNumber'] as String,
      invoiceDate: DateTime.parse(json['invoiceDate'] as String),
      dueDate: json['dueDate'] != null
          ? DateTime.parse(json['dueDate'] as String)
          : null,
      customerName: json['customerName'] as String,
      customerEmail: json['customerEmail'] as String?,
      customerPhone: json['customerPhone'] as String?,
      customerAddress: json['customerAddress'] as String?,
      customerGstNumber: json['customerGstNumber'] as String?,
      items: (json['items'] as List)
          .map(
            (item) => InvoiceItemModel.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
      additionalDiscount: json['additionalDiscount'] != null
          ? (json['additionalDiscount'] as num).toDouble()
          : null,
      notes: json['notes'] as String?,
      termsAndConditions: json['termsAndConditions'] as String?,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'companyId': companyId,
      'invoiceNumber': invoiceNumber,
      'invoiceDate': invoiceDate.toIso8601String(),
      'dueDate': dueDate?.toIso8601String(),
      'customerName': customerName,
      'customerEmail': customerEmail,
      'customerPhone': customerPhone,
      'customerAddress': customerAddress,
      'customerGstNumber': customerGstNumber,
      'items': items
          .map(
            (item) => InvoiceItemModel(
              description: item.description,
              quantity: item.quantity,
              rate: item.rate,
              discount: item.discount,
              taxPercent: item.taxPercent,
            ).toJson(),
          )
          .toList(),
      'additionalDiscount': additionalDiscount,
      'notes': notes,
      'termsAndConditions': termsAndConditions,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory InvoiceModel.fromEntity(InvoiceEntity entity) {
    return InvoiceModel(
      id: entity.id,
      userId: entity.userId,
      companyId: entity.companyId,
      invoiceNumber: entity.invoiceNumber,
      invoiceDate: entity.invoiceDate,
      dueDate: entity.dueDate,
      customerName: entity.customerName,
      customerEmail: entity.customerEmail,
      customerPhone: entity.customerPhone,
      customerAddress: entity.customerAddress,
      customerGstNumber: entity.customerGstNumber,
      items: entity.items,
      additionalDiscount: entity.additionalDiscount,
      notes: entity.notes,
      termsAndConditions: entity.termsAndConditions,
      status: entity.status,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }
}
