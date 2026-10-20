class CompanySQLModel {
  final int? id;
  final String companyId;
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
  final bool isSynced;

  CompanySQLModel({
    this.id,
    required this.companyId,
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
    required this.isSynced,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'companyId': companyId,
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
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
      'isSynced': isSynced ? 1 : 0,
    };
  }

  factory CompanySQLModel.fromMap(Map<String, dynamic> map) {
    return CompanySQLModel(
      id: map['id'] as int?,
      companyId: map['companyId'] as String,
      userId: map['userId'] as String,
      name: map['name'] as String,
      gstNumber: map['gstNumber'] as String?,
      logoUrl: map['logoUrl'] as String?,
      address: map['address'] as String?,
      city: map['city'] as String?,
      state: map['state'] as String?,
      pincode: map['pincode'] as String?,
      country: map['country'] as String?,
      phone: map['phone'] as String?,
      email: map['email'] as String?,
      website: map['website'] as String?,
      bankName: map['bankName'] as String?,
      accountNumber: map['accountNumber'] as String?,
      ifscCode: map['ifscCode'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt'] as int),
      isSynced: (map['isSynced'] as int) == 1,
    );
  }

  CompanySQLModel copyWith({
    int? id,
    String? companyId,
    String? userId,
    String? name,
    String? gstNumber,
    String? logoUrl,
    String? address,
    String? city,
    String? state,
    String? pincode,
    String? country,
    String? phone,
    String? email,
    String? website,
    String? bankName,
    String? accountNumber,
    String? ifscCode,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isSynced,
  }) {
    return CompanySQLModel(
      id: id ?? this.id,
      companyId: companyId ?? this.companyId,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      gstNumber: gstNumber ?? this.gstNumber,
      logoUrl: logoUrl ?? this.logoUrl,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      pincode: pincode ?? this.pincode,
      country: country ?? this.country,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      bankName: bankName ?? this.bankName,
      accountNumber: accountNumber ?? this.accountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
