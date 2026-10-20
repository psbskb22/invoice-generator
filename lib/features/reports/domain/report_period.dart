import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';

import '../../../core/data/json.dart';
import '../../../core/gst/financial_year.dart';

/// A span of calendar days a report covers, both ends included.
class ReportPeriod extends Equatable {
  const ReportPeriod(this.from, this.to, this.label);

  /// April to March of [financialYear], e.g. `2026-27`.
  factory ReportPeriod.financialYear(String financialYear) {
    final (from, to) = FinancialYear.range(financialYear);
    return ReportPeriod(from, to, 'FY $financialYear');
  }

  /// Quarter [quarter] (1 = April to June) of [financialYear], the period
  /// of a quarterly GSTR-1.
  factory ReportPeriod.quarter(String financialYear, int quarter) {
    final (start, _) = FinancialYear.range(financialYear);
    final from = DateTime.utc(start.year, start.month + 3 * (quarter - 1));
    final to = DateTime.utc(from.year, from.month + 3, 0);
    return ReportPeriod(from, to, 'Q$quarter $financialYear');
  }

  factory ReportPeriod.month(int year, int month) => ReportPeriod(
    DateTime.utc(year, month),
    DateTime.utc(year, month + 1, 0),
    DateFormat('MMMM yyyy').format(DateTime(year, month)),
  );

  final DateTime from;
  final DateTime to;
  final String label;

  bool contains(DateTime day) {
    final date = Json.dateOnly(day);
    return !date.isBefore(from) && !date.isAfter(to);
  }

  /// The months of this period, oldest first.
  List<ReportPeriod> get months => [
    for (
      var month = DateTime.utc(from.year, from.month);
      !month.isAfter(to);
      month = DateTime.utc(month.year, month.month + 1)
    )
      ReportPeriod.month(month.year, month.month),
  ];

  /// `2026-04-01_2027-03-31`, for export file names.
  String get slug => '${Json.day(from)}_${Json.day(to)}';

  @override
  List<Object?> get props => [from, to];
}
