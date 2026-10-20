import 'package:intl/intl.dart';

abstract final class Dates {
  static final _medium = DateFormat('d MMM yyyy');
  static final _numeric = DateFormat('dd/MM/yyyy');

  /// `21 Oct 2026`.
  static String medium(DateTime date) => _medium.format(date);

  /// `21/10/2026`, the usual Indian invoice format.
  static String numeric(DateTime date) => _numeric.format(date);
}
