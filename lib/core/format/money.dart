import 'package:intl/intl.dart';

/// Rupee amounts held as whole paise.
abstract final class Money {
  static final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  static final _plain = NumberFormat.decimalPatternDigits(
    locale: 'en_IN',
    decimalDigits: 2,
  );

  /// `₹1,23,456.78` (Indian digit grouping).
  static String format(int paise) => _currency.format(paise / 100);

  /// `1,23,456.78`, for tables where the column already says ₹.
  static String plain(int paise) => _plain.format(paise / 100);

  /// `₹950`, `₹45K`, `₹1.2L`, `₹3.4Cr`: the Indian short forms, for chart
  /// axes and headline figures.
  static String compact(int paise) {
    final rupees = paise / 100;
    final size = rupees.abs();
    final sign = rupees < 0 ? '-' : '';
    String short(double value, String unit) {
      final text = value >= 100
          ? value.toStringAsFixed(0)
          : value.toStringAsFixed(1);
      return '$sign₹${text.endsWith('.0') ? text.substring(0, text.length - 2) : text}$unit';
    }

    if (size >= 1e7) return short(size / 1e7, 'Cr');
    if (size >= 1e5) return short(size / 1e5, 'L');
    if (size >= 1e3) return short(size / 1e3, 'K');
    return '$sign₹${size.round()}';
  }

  /// `1234.5` style text for editing: no grouping, no trailing zeros.
  static String editable(int paise) {
    final rupees = paise ~/ 100;
    final rest = (paise % 100).abs();
    if (rest == 0) return '$rupees';
    final fraction = rest.toString().padLeft(2, '0');
    return '$rupees.${fraction.endsWith('0') ? fraction[0] : fraction}';
  }

  /// Parses what people type: `1,234.50`, `₹ 99.9`, `1234`. Returns `null`
  /// when it is not an amount or has more than two decimals.
  static int? parse(String input) {
    final text = input.replaceAll(RegExp(r'[₹,\s]'), '');
    final match = RegExp(r'^(-?)(\d*)(?:\.(\d{0,2}))?$').firstMatch(text);
    if (match == null || (match[2]!.isEmpty && (match[3] ?? '').isEmpty)) {
      return null;
    }
    final rupees = int.parse(match[2]!.isEmpty ? '0' : match[2]!);
    final paise = int.parse((match[3] ?? '').padRight(2, '0'));
    final value = rupees * 100 + paise;
    return match[1] == '-' ? -value : value;
  }
}
