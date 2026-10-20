/// JSON conventions shared by every stored entity.
///
/// - Calendar dates (issue date, due date) are `yyyy-MM-dd` strings, decoded
///   to UTC midnight, so they never shift across time zones.
/// - Moments (created, updated) are epoch milliseconds.
/// - Money is whole paise (`int`); rates and discounts are basis points
///   (1800 = 18%).
abstract final class Json {
  static String day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static DateTime parseDay(String value) {
    final parts = value.split('-').map(int.parse).toList();
    return DateTime.utc(parts[0], parts[1], parts[2]);
  }

  static DateTime? parseDayOrNull(Object? value) =>
      value is String ? parseDay(value) : null;

  /// The calendar date of [date] as UTC midnight, dropping the time.
  static DateTime dateOnly(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  static int moment(DateTime value) => value.millisecondsSinceEpoch;

  static DateTime parseMoment(Object? value) => value is int
      ? DateTime.fromMillisecondsSinceEpoch(value)
      : DateTime.fromMillisecondsSinceEpoch(0);

  /// [json] without entries whose value is `null`, to keep records small.
  static Map<String, dynamic> compact(Map<String, dynamic> json) => {
    for (final entry in json.entries)
      if (entry.value != null) entry.key: entry.value,
  };
}
