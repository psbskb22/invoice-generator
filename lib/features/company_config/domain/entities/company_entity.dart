import 'package:equatable/equatable.dart';

class CompanyEntity extends Equatable {
  final String id;
  final String userId;
  final String name;
  final String? gstNumber;
  final String? logoUrl;
  final String? address;
  final String? city;
  final String? state;
  final String? pincode;
  final String? country;
  final String? phone;
  final String? email;
  final String? website;
  final String? bankName;
  final String? accountNumber;
  final String? ifscCode;
  final DateTime createdAt;
  final DateTime updatedAt;

  const CompanyEntity({
    required this.id,
    required this.userId,
    required this.name,
    this.gstNumber,
    this.logoUrl,
    this.address,
    this.city,
    this.state,
    this.pincode,
    this.country,
    this.phone,
    this.email,
    this.website,
    this.bankName,
    this.accountNumber,
    this.ifscCode,
    required this.createdAt,
    required this.updatedAt,
  });

  @override
  List<Object?> get props => [
    id,
    userId,
    name,
    gstNumber,
    logoUrl,
    address,
    city,
    state,
    pincode,
    country,
    phone,
    email,
    website,
    bankName,
    accountNumber,
    ifscCode,
    createdAt,
    updatedAt,
  ];
}
