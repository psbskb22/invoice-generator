import 'package:equatable/equatable.dart';

import '../gst/indian_state.dart';
import 'json.dart';

class Address extends Equatable {
  const Address({
    this.line1,
    this.line2,
    this.city,
    this.pincode,
    this.stateCode,
    this.country = 'India',
  });

  final String? line1;
  final String? line2;
  final String? city;
  final String? pincode;

  /// GST state code, e.g. `29` for Karnataka.
  final String? stateCode;
  final String country;

  IndianState? get state => IndianState.byCode(stateCode);

  bool get isEmpty =>
      [line1, line2, city, pincode].every((v) => v == null || v.isEmpty);

  /// Printable lines, skipping empty parts.
  List<String> get lines => [
    if (line1?.isNotEmpty == true) line1!,
    if (line2?.isNotEmpty == true) line2!,
    [
      if (city?.isNotEmpty == true) city!,
      if (state != null) state!.name,
      if (pincode?.isNotEmpty == true) pincode!,
    ].join(', '),
  ].where((line) => line.isNotEmpty).toList();

  factory Address.fromJson(Map<String, dynamic> json) => Address(
    line1: json['line1'] as String?,
    line2: json['line2'] as String?,
    city: json['city'] as String?,
    pincode: json['pincode'] as String?,
    stateCode: json['stateCode'] as String?,
    country: json['country'] as String? ?? 'India',
  );

  Map<String, dynamic> toJson() => Json.compact({
    'line1': line1,
    'line2': line2,
    'city': city,
    'pincode': pincode,
    'stateCode': stateCode,
    'country': country,
  });

  @override
  List<Object?> get props => [line1, line2, city, pincode, stateCode, country];
}
