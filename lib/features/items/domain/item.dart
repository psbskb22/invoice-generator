import 'package:equatable/equatable.dart';

import '../../../core/data/json.dart';

enum ItemKind {
  goods,
  service;

  /// HSN codes classify goods, SAC codes classify services.
  String get codeLabel => this == goods ? 'HSN' : 'SAC';
}

/// A product or service in the catalog, used to fill invoice lines.
class Item extends Equatable {
  const Item({
    required this.id,
    required this.name,
    required this.createdAt,
    this.description,
    this.kind = ItemKind.goods,
    this.hsnSac,
    this.unit = 'NOS',
    this.ratePaise = 0,
    this.gstRateBp = 1800,
    this.priceIncludesTax = false,
  });

  final String id;
  final String name;
  final String? description;
  final ItemKind kind;
  final String? hsnSac;

  /// GST unit quantity code, e.g. `NOS`, `KGS`, `HRS`.
  final String unit;

  /// Price per unit in paise.
  final int ratePaise;

  /// GST rate in basis points (1800 = 18%).
  final int gstRateBp;

  /// Whether [ratePaise] already includes GST.
  final bool priceIncludesTax;
  final DateTime createdAt;

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String?,
    kind: ItemKind.values.byName(json['kind'] as String? ?? 'goods'),
    hsnSac: json['hsnSac'] as String?,
    unit: json['unit'] as String? ?? 'NOS',
    ratePaise: json['ratePaise'] as int? ?? 0,
    gstRateBp: json['gstRateBp'] as int? ?? 1800,
    priceIncludesTax: json['priceIncludesTax'] as bool? ?? false,
    createdAt: Json.parseMoment(json['createdAt']),
  );

  Map<String, dynamic> toJson() => Json.compact({
    'id': id,
    'name': name,
    'description': description,
    'kind': kind.name,
    'hsnSac': hsnSac,
    'unit': unit,
    'ratePaise': ratePaise,
    'gstRateBp': gstRateBp,
    'priceIncludesTax': priceIncludesTax,
    'createdAt': Json.moment(createdAt),
  });

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    kind,
    hsnSac,
    unit,
    ratePaise,
    gstRateBp,
    priceIncludesTax,
    createdAt,
  ];
}
