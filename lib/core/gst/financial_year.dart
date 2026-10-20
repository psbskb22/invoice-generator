/// India's financial year runs from 1 April to 31 March.
abstract final class FinancialYear {
  /// `2026-27` for any date from 1 April 2026 to 31 March 2027.
  static String of(DateTime date) {
    final start = date.month >= 4 ? date.year : date.year - 1;
    return '$start-${((start + 1) % 100).toString().padLeft(2, '0')}';
  }

  /// First and last day of [label], e.g. `2026-27`, as UTC midnights.
  static (DateTime start, DateTime end) range(String label) {
    final start = int.parse(label.substring(0, 4));
    return (DateTime.utc(start, 4, 1), DateTime.utc(start + 1, 3, 31));
  }
}
