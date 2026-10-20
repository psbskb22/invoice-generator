import 'indian_state.dart';

/// GSTIN format and checksum checks.
///
/// A GSTIN is 15 characters: state code (2 digits), PAN (10), entity number
/// (1), the letter `Z`, and a check character.
abstract final class Gstin {
  static final _pattern = RegExp(
    r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$',
  );
  static const _alphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';

  /// Upper-cases and strips spaces, as people often type them.
  static String normalize(String value) =>
      value.replaceAll(RegExp(r'\s'), '').toUpperCase();

  /// `null` when [value] is a valid GSTIN, otherwise the reason.
  static String? validate(String value) {
    final gstin = normalize(value);
    if (gstin.length != 15) return 'A GSTIN has 15 characters';
    if (!_pattern.hasMatch(gstin)) return 'This is not a valid GSTIN format';
    if (IndianState.byCode(gstin.substring(0, 2)) == null) {
      return 'The first two digits are not a GST state code';
    }
    if (checkCharacter(gstin.substring(0, 14)) != gstin[14]) {
      return 'The last character does not match; check for typos';
    }
    return null;
  }

  static bool isValid(String value) => validate(value) == null;

  /// The check character for the first 14 characters of a GSTIN.
  static String checkCharacter(String first14) {
    var sum = 0;
    for (var i = 0; i < 14; i++) {
      final product = _alphabet.indexOf(first14[i]) * (i.isEven ? 1 : 2);
      sum += product ~/ 36 + product % 36;
    }
    return _alphabet[(36 - sum % 36) % 36];
  }

  /// The GST state code a GSTIN belongs to.
  static String stateCodeOf(String gstin) => normalize(gstin).substring(0, 2);

  /// The PAN embedded in a GSTIN.
  static String panOf(String gstin) => normalize(gstin).substring(2, 12);
}
