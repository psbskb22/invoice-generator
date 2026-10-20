class InvoiceSQLModel {
  final int? id;
  final String invoiceId;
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
  final List<InvoiceItemSQL> items;
  final double? additionalDiscount;
  final String? notes;
  final String? termsAndConditions;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isSynced;

  InvoiceSQLModel({
    this.id,
    required this.invoiceId,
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
    required this.isSynced,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoiceId': invoiceId,
      'userId': userId,
      'companyId': companyId,
      'invoiceNumber': invoiceNumber,
      'invoiceDate': invoiceDate.millisecondsSinceEpoch,
      'dueDate': dueDate?.millisecondsSinceEpoch,
      'customerName': customerName,
      'customerEmail': customerEmail,
      'customerPhone': customerPhone,
      'customerAddress': customerAddress,
      'customerGstNumber': customerGstNumber,
      'additionalDiscount': additionalDiscount,
      'notes': notes,
      'termsAndConditions': termsAndConditions,
      'status': status,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory InvoiceSQLModel.fromMap(
    Map<String, dynamic> map, {
    List<InvoiceItemSQL>? items,
  }) {
    return InvoiceSQLModel(
      id: map['id'] as int?,
      invoiceId: map['invoiceId'] as String,
      userId: map['userId'] as String,
      companyId: map['companyId'] as String,
      invoiceNumber: map['invoiceNumber'] as String,
      invoiceDate: DateTime.fromMillisecondsSinceEpoch(
        map['invoiceDate'] as int,
      ),
      dueDate: map['dueDate'] != null
          ? DateTime.fromMillisecondsSinceEpoch(map['dueDate'] as int)
          : null,
      customerName: map['customerName'] as String,
      customerEmail: map['customerEmail'] as String?,
      customerPhone: map['customerPhone'] as String?,
      customerAddress: map['customerAddress'] as String?,
      customerGstNumber: map['customerGstNumber'] as String?,
      items: items ?? [],
      additionalDiscount: map['additionalDiscount'] as double?,
      notes: map['notes'] as String?,
      termsAndConditions: map['termsAndConditions'] as String?,
      status: map['status'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
      isSynced: (map['isSynced'] as int) == 1,
    );
  }

  InvoiceSQLModel copyWith({
    int? id,
    String? invoiceId,
    String? userId,
    String? companyId,
    String? invoiceNumber,
    DateTime? invoiceDate,
    DateTime? dueDate,
    String? customerName,
    String? customerEmail,
    String? customerPhone,
    String? customerAddress,
    String? customerGstNumber,
    List<InvoiceItemSQL>? items,
    double? additionalDiscount,
    String? notes,
    String? termsAndConditions,
    String? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSynced,
  }) {
    return InvoiceSQLModel(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      userId: userId ?? this.userId,
      companyId: companyId ?? this.companyId,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      invoiceDate: invoiceDate ?? this.invoiceDate,
      dueDate: dueDate ?? this.dueDate,
      customerName: customerName ?? this.customerName,
      customerEmail: customerEmail ?? this.customerEmail,
      customerPhone: customerPhone ?? this.customerPhone,
      customerAddress: customerAddress ?? this.customerAddress,
      customerGstNumber: customerGstNumber ?? this.customerGstNumber,
      items: items ?? this.items,
      additionalDiscount: additionalDiscount ?? this.additionalDiscount,
      notes: notes ?? this.notes,
      termsAndConditions: termsAndConditions ?? this.termsAndConditions,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}

class InvoiceItemSQL {
  final int? id;
  final String invoiceId;
  final String description;
  final double quantity;
  final double rate;
  final double? discount;
  final double? taxPercent;

  InvoiceItemSQL({
    this.id,
    required this.invoiceId,
    required this.description,
    required this.quantity,
    required this.rate,
    this.discount,
    this.taxPercent,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'invoiceId': invoiceId,
      'description': description,
      'quantity': quantity,
      'rate': rate,
      'discount': discount,
      'taxPercent': taxPercent,
    };
  }

  factory InvoiceItemSQL.fromMap(Map<String, dynamic> map) {
    return InvoiceItemSQL(
      id: map['id'] as int?,
      invoiceId: map['invoiceId'] as String,
      description: map['description'] as String,
      quantity: map['quantity'] as double,
      rate: map['rate'] as double,
      discount: map['discount'] as double?,
      taxPercent: map['taxPercent'] as double?,
    );
  }
}
