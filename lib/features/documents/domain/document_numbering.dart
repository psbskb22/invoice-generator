import '../../business/domain/business.dart';
import 'document.dart';

/// Document numbers: `PREFIX/FY/0001`, e.g. `INV/2026-27/0001`.
///
/// GST invoice numbers must be consecutive within a financial year, unique,
/// and at most 16 characters (letters, digits, `-` and `/`).
abstract final class DocumentNumbering {
  static const maxLength = 16;

  /// Characters taken by `/2026-27/`.
  static const _fixedLength = 9;

  static String prefixFor(DocumentType type, NumberingSettings settings) =>
      switch (type) {
        DocumentType.invoice => settings.invoicePrefix,
        DocumentType.quote => settings.quotePrefix,
        DocumentType.creditNote => settings.creditNotePrefix,
      };

  static String format(
    String prefix,
    String financialYear,
    int sequence,
    int digits,
  ) => '$prefix/$financialYear/${sequence.toString().padLeft(digits, '0')}';

  /// The running number of [number] in its series, or `null` when it
  /// belongs to another series.
  static int? sequenceOf(String number, String prefix, String financialYear) {
    final head = '$prefix/$financialYear/';
    if (!number.startsWith(head)) return null;
    return int.tryParse(number.substring(head.length));
  }

  /// The number after the highest one in [existing] for this series.
  static String next(
    Iterable<String> existing, {
    required String prefix,
    required String financialYear,
    required int digits,
  }) {
    var highest = 0;
    for (final number in existing) {
      final sequence = sequenceOf(number, prefix, financialYear);
      if (sequence != null && sequence > highest) highest = sequence;
    }
    return format(prefix, financialYear, highest + 1, digits);
  }

  /// Longest prefix that keeps numbers within 16 characters.
  static int maxPrefixLength(int digits) => maxLength - _fixedLength - digits;

  /// `null` when [prefix] is usable with [digits]-digit numbers.
  static String? validatePrefix(String prefix, int digits) {
    if (prefix.isEmpty) return 'Enter a prefix';
    if (!RegExp(r'^[A-Za-z0-9-]+$').hasMatch(prefix)) {
      return 'Use letters, digits and hyphens only';
    }
    final max = maxPrefixLength(digits);
    if (prefix.length > max) {
      return 'At most $max characters, to keep numbers within 16';
    }
    return null;
  }
}
