/// An Indian state or union territory with its GST state code.
class IndianState {
  const IndianState(this.code, this.name, {this.usesUtgst = false});

  /// Two-digit GST code, also the first two characters of a GSTIN.
  final String code;
  final String name;

  /// Union territories without a legislature levy UTGST instead of SGST.
  final bool usesUtgst;

  /// Label for the state half of intra-state tax.
  String get stateTaxLabel => usesUtgst ? 'UTGST' : 'SGST';

  static const all = [
    IndianState('01', 'Jammu and Kashmir'),
    IndianState('02', 'Himachal Pradesh'),
    IndianState('03', 'Punjab'),
    IndianState('04', 'Chandigarh', usesUtgst: true),
    IndianState('05', 'Uttarakhand'),
    IndianState('06', 'Haryana'),
    IndianState('07', 'Delhi'),
    IndianState('08', 'Rajasthan'),
    IndianState('09', 'Uttar Pradesh'),
    IndianState('10', 'Bihar'),
    IndianState('11', 'Sikkim'),
    IndianState('12', 'Arunachal Pradesh'),
    IndianState('13', 'Nagaland'),
    IndianState('14', 'Manipur'),
    IndianState('15', 'Mizoram'),
    IndianState('16', 'Tripura'),
    IndianState('17', 'Meghalaya'),
    IndianState('18', 'Assam'),
    IndianState('19', 'West Bengal'),
    IndianState('20', 'Jharkhand'),
    IndianState('21', 'Odisha'),
    IndianState('22', 'Chhattisgarh'),
    IndianState('23', 'Madhya Pradesh'),
    IndianState('24', 'Gujarat'),
    IndianState(
      '26',
      'Dadra and Nagar Haveli and Daman and Diu',
      usesUtgst: true,
    ),
    IndianState('27', 'Maharashtra'),
    IndianState('29', 'Karnataka'),
    IndianState('30', 'Goa'),
    IndianState('31', 'Lakshadweep', usesUtgst: true),
    IndianState('32', 'Kerala'),
    IndianState('33', 'Tamil Nadu'),
    IndianState('34', 'Puducherry'),
    IndianState('35', 'Andaman and Nicobar Islands', usesUtgst: true),
    IndianState('36', 'Telangana'),
    IndianState('37', 'Andhra Pradesh'),
    IndianState('38', 'Ladakh', usesUtgst: true),
    IndianState('97', 'Other Territory'),
  ];

  static IndianState? byCode(String? code) {
    for (final state in all) {
      if (state.code == code) return state;
    }
    return null;
  }

  @override
  String toString() => '$code - $name';
}
