import '../../../core/data/json.dart';
import 'recurring_profile.dart';

extension RecurrenceSchedule on RecurrenceFrequency {
  /// The run [n] periods after [start] (n = 0 is [start] itself).
  ///
  /// Counting from the start rather than from the previous run keeps the
  /// day of the month: a schedule starting on 31 January runs on 28 (or 29)
  /// February and then 31 March, not 28 March.
  DateTime occurrence(DateTime start, int n) {
    final day = Json.dateOnly(start);
    return switch (this) {
      RecurrenceFrequency.weekly => day.add(Duration(days: 7 * n)),
      RecurrenceFrequency.monthly => _addMonths(day, n),
      RecurrenceFrequency.quarterly => _addMonths(day, 3 * n),
      RecurrenceFrequency.yearly => _addMonths(day, 12 * n),
    };
  }
}

extension RecurringProfileSchedule on RecurringProfile {
  /// The date of run [n], or `null` when it falls after [endDate].
  DateTime? runDate(int n) {
    final date = frequency.occurrence(startDate, n);
    final end = endDate;
    if (end != null && date.isAfter(Json.dateOnly(end))) return null;
    return date;
  }

  /// Runs due on or before [today] that have not been made yet, oldest
  /// first: all of them after days offline.
  List<DateTime> dueRuns(DateTime today) {
    if (!active) return const [];
    final until = Json.dateOnly(today);
    final runs = <DateTime>[];
    for (var n = generatedCount; ; n++) {
      final date = runDate(n);
      if (date == null || date.isAfter(until)) break;
      runs.add(date);
    }
    return runs;
  }
}

DateTime _addMonths(DateTime start, int months) {
  final index = start.month - 1 + months;
  final year = start.year + index ~/ 12;
  final month = index % 12 + 1;
  final lastDay = DateTime.utc(year, month + 1, 0).day;
  return DateTime.utc(year, month, start.day < lastDay ? start.day : lastDay);
}
