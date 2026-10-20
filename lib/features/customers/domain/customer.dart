import 'package:equatable/equatable.dart';

import '../../../core/data/address.dart';
import '../../../core/data/json.dart';

class Customer extends Equatable {
  const Customer({
    required this.id,
    required this.name,
    required this.createdAt,
    this.gstin,
    this.billingAddress = const Address(),
    this.shippingAddress,
    this.email,
    this.phone,
    this.notes,
  });

  final String id;
  final String name;

  /// Present for registered (B2B) customers.
  final String? gstin;
  final Address billingAddress;

  /// `null` when goods ship to the billing address.
  final Address? shippingAddress;
  final String? email;
  final String? phone;
  final String? notes;
  final DateTime createdAt;

  bool get isRegistered => gstin?.isNotEmpty == true;

  /// GST state of the customer, from the GSTIN or else the billing address.
  String? get stateCode => isRegistered
      ? gstin!.substring(0, 2)
      : billingAddress.stateCode;

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
    id: json['id'] as String,
    name: json['name'] as String,
    gstin: json['gstin'] as String?,
    billingAddress: Address.fromJson(
      json['billingAddress'] as Map<String, dynamic>? ?? const {},
    ),
    shippingAddress: switch (json['shippingAddress']) {
      final Map<String, dynamic> address => Address.fromJson(address),
      _ => null,
    },
    email: json['email'] as String?,
    phone: json['phone'] as String?,
    notes: json['notes'] as String?,
    createdAt: Json.parseMoment(json['createdAt']),
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'name': name,
    'gstin': gstin,
    'billingAddress': billingAddress.toJson(),
    'shippingAddress': shippingAddress?.toJson(),
    'email': email,
    'phone': phone,
    'notes': notes,
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    name,
    gstin,
    billingAddress,
    shippingAddress,
    email,
    phone,
    notes,
    createdAt,
  ];
}
