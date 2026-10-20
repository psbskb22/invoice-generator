/// UPI payment links, printed as a QR code on invoices so customers can pay
/// from any UPI app.
abstract final class Upi {
  static final _id = RegExp(r'^[\w.\-]{2,256}@[A-Za-z][A-Za-z0-9]{1,63}$');

  /// Whether [id] looks like a UPI ID (VPA), e.g. `acme@okicici`.
  static bool isValidId(String id) => _id.hasMatch(id.trim());

  /// A `upi://pay` link for [upiId] following the NPCI deep-link format.
  ///
  /// [amountPaise] pre-fills the amount; [note] (the invoice number) shows in
  /// the payer's app and on both bank statements. Values are percent-encoded
  /// with spaces as `%20`, since some UPI apps misread `+`; the `@` in the
  /// ID stays as it is.
  static String payLink({
    required String upiId,
    required String payeeName,
    int? amountPaise,
    String? note,
  }) {
    final params = {
      'pa': upiId.trim(),
      'pn': payeeName.trim(),
      if (amountPaise != null && amountPaise > 0) 'am': _amount(amountPaise),
      'cu': 'INR',
      if (note != null && note.trim().isNotEmpty) 'tn': note.trim(),
    };
    final query = [
      for (final MapEntry(:key, :value) in params.entries)
        '$key=${Uri.encodeComponent(value).replaceAll('%40', '@')}',
    ].join('&');
    return 'upi://pay?$query';
  }

  /// `1062.00`: rupees with exactly two decimals, as UPI expects.
  static String _amount(int paise) =>
      '${paise ~/ 100}.${(paise % 100).toString().padLeft(2, '0')}';
}
