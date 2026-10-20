import '../../domain/entities/company_entity.dart';

class CompanyModel extends CompanyEntity {
  const CompanyModel({
    required super.id,
    required super.userId,
    required super.name,
    super.gstNumber,
    super.logoUrl,
    super.address,
    super.city,
    super.state,
    super.pincode,
    super.country,
    super.phone,
    super.email,
    super.website,
    super.bankName,
    super.accountNumber,
    super.ifscCode,
    required super.createdAt,
    required super.updatedAt,
  });

  factory CompanyModel.fromJson(Map<String, dynamic> json) {
    return CompanyModel(
      id: json['id'] as String,
      userId: json['userId'] as String,
      name: json['name'] as String,
      gstNumber: json['gstNumber'] as String?,
      logoUrl: json['logoUrl'] as String?,
      address: json['address'] as String?,
      city: json['city'] as String?,
      state: json['state'] as String?,
      pincode: json['pincode'] as String?,
      country: json['country'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      website: json['website'] as String?,
      bankName: json['bankName'] as String?,
      accountNumber: json['accountNumber'] as String?,
      ifscCode: json['ifscCode'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'name': name,
      'gstNumber': gstNumber,
      'logoUrl': logoUrl,
      'address': address,
      'city': city,
      'state': state,
      'pincode': pincode,
      'country': country,
      'phone': phone,
      'email': email,
      'website': website,
      'bankName': bankName,
      'accountNumber': accountNumber,
      'ifscCode': ifscCode,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory CompanyModel.fromEntity(CompanyEntity entity) {
    return CompanyModel(
      id: entity.id,
      userId: entity.userId,
      name: entity.name,
      gstNumber: entity.gstNumber,
      logoUrl: entity.logoUrl,
      address: entity.address,
      city: entity.city,
      state: entity.state,
      pincode: entity.pincode,
      country: entity.country,
      phone: entity.phone,
      email: entity.email,
      website: entity.website,
      bankName: entity.bankName,
      accountNumber: entity.accountNumber,
      ifscCode: entity.ifscCode,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }
}
