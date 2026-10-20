import 'package:syncfusion_flutter_xlsio/xlsio.dart' as xlsio;

import '../../../core/data/json.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';

/// What a column holds, which decides how it is shown and exported.
enum CellKind {
  text,

  /// Whole paise, shown as rupees.
  money,

  /// A plain number, e.g. a quantity or a count.
  number,

  /// Basis points, shown as a percentage.
  rate,
  date,
}

class ReportColumn {
  const ReportColumn(this.label, [this.kind = CellKind.text]);

  final String label;
  final CellKind kind;

  bool get isNumeric => kind != CellKind.text && kind != CellKind.date;
}

/// A report section as rows and columns, shown on screen and exported to
/// CSV or Excel the same way.
class ReportTable {
  const ReportTable({
    required this.title,
    required this.columns,
    required this.rows,
    this.totals,
    this.note,
  });

  final String title;
  final List<ReportColumn> columns;

  /// Cells match [columns]: `String`, `int` paise or basis points, `num`,
  /// `DateTime`, or `null` for blank.
  final List<List<Object?>> rows;

  /// A totals row, if the section has one.
  final List<Object?>? totals;

  /// A caveat shown under the table.
  final String? note;

  /// [value] as shown on screen.
  static String display(Object? value, CellKind kind) => switch (value) {
    null => '',
    final int paise when kind == CellKind.money => Money.plain(paise),
    final int bp when kind == CellKind.rate => _rate(bp),
    final DateTime date => Dates.medium(date),
    final double number => _number(number),
    _ => '$value',
  };

  /// [value] as written to CSV: unformatted rupees, ISO dates.
  static String _csvValue(Object? value, CellKind kind) => switch (value) {
    null => '',
    final int paise when kind == CellKind.money => _rupees(paise),
    final int bp when kind == CellKind.rate => _rate(bp).replaceAll('%', ''),
    final DateTime date => Json.day(date),
    final double number => _number(number),
    _ => '$value',
  };

  /// RFC 4180 CSV with a header row, CRLF line ends and a UTF-8 byte order
  /// mark so Excel reads ₹ and names correctly.
  String toCsv() {
    String escape(String cell) =>
        RegExp(r'[",\r\n]').hasMatch(cell) || cell.startsWith(' ')
        ? '"${cell.replaceAll('"', '""')}"'
        : cell;
    String line(List<Object?> cells) => [
      for (var i = 0; i < columns.length; i++)
        escape(_csvValue(i < cells.length ? cells[i] : null, columns[i].kind)),
    ].join(',');

    return '﻿${[columns.map((c) => escape(c.label)).join(','), for (final row in rows) line(row), if (totals != null) line(totals!)].join('\r\n')}\r\n';
  }

  /// Writes this table into [sheet] with a bold header, number formats and
  /// fitted columns.
  void writeTo(xlsio.Worksheet sheet) {
    for (var c = 0; c < columns.length; c++) {
      final cell = sheet.getRangeByIndex(1, c + 1)..setText(columns[c].label);
      cell.cellStyle.bold = true;
    }
    void write(int rowIndex, List<Object?> cells, {bool bold = false}) {
      for (var c = 0; c < columns.length; c++) {
        final value = c < cells.length ? cells[c] : null;
        if (value == null) continue;
        final cell = sheet.getRangeByIndex(rowIndex, c + 1);
        switch ((value, columns[c].kind)) {
          case (final int paise, CellKind.money):
            cell
              ..setNumber(paise / 100)
              ..numberFormat = '#,##0.00';
          case (final int bp, CellKind.rate):
            cell
              ..setNumber(bp / 10000)
              ..numberFormat = '0.###%';
          case (final num number, _):
            cell.setNumber(number.toDouble());
          case (final DateTime date, _):
            cell
              ..setDateTime(date)
              ..numberFormat = 'dd-mmm-yyyy';
          default:
            cell.setText('$value');
        }
        if (bold) cell.cellStyle.bold = true;
      }
    }

    for (var r = 0; r < rows.length; r++) {
      write(r + 2, rows[r]);
    }
    if (totals != null) write(rows.length + 2, totals!, bold: true);
    for (var c = 1; c <= columns.length; c++) {
      sheet.autoFitColumn(c);
    }
  }

  /// An Excel workbook with one sheet per table.
  static List<int> toXlsx(List<ReportTable> tables) {
    final workbook = xlsio.Workbook(tables.length);
    final used = <String>{};
    try {
      for (var i = 0; i < tables.length; i++) {
        final sheet = workbook.worksheets[i]
          ..name = _sheetName(tables[i].title, used);
        tables[i].writeTo(sheet);
      }
      return workbook.saveAsStream();
    } finally {
      workbook.dispose();
    }
  }

  /// Excel sheet names: at most 31 characters, none of `\/?*[]:`, unique.
  static String _sheetName(String title, Set<String> used) {
    final clean = title.replaceAll(RegExp(r'[\\/?*\[\]:]'), '-').trim();
    final base = clean.length > 28 ? clean.substring(0, 28) : clean;
    var name = base.isEmpty ? 'Sheet' : base;
    for (var n = 2; !used.add(name.toLowerCase()); n++) {
      name = '$base $n';
    }
    return name;
  }

  static String _rupees(int paise) {
    final sign = paise < 0 ? '-' : '';
    final value = paise.abs();
    return '$sign${value ~/ 100}.${(value % 100).toString().padLeft(2, '0')}';
  }

  static String _rate(int bp) {
    final percent = (bp / 100).toStringAsFixed(3);
    return '${percent.replaceFirst(RegExp(r'\.?0+$'), '')}%';
  }

  static String _number(double number) => number == number.roundToDouble()
      ? number.toStringAsFixed(0)
      : number
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
}
