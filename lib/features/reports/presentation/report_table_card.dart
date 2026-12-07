import 'dart:convert';
import 'dart:typed_data';

import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/widgets/common.dart';
import '../../../core/services/file_export_service.dart';
import '../domain/report_table.dart';

/// A report table on screen: scrolls sideways when wide, with its totals,
/// note and a CSV download.
class ReportTableCard extends StatelessWidget {
  const ReportTableCard({
    super.key,
    required this.table,
    required this.fileName,
  });

  final ReportTable table;

  /// CSV file name without the extension.
  final String fileName;

  Future<void> _downloadCsv(BuildContext context) async {
    final saved = await JustDi.get<FileExportService>().save(
      Uint8List.fromList(utf8.encode(table.toCsv())),
      fileName: '$fileName.csv',
      mimeType: 'text/csv',
    );
    if (saved && context.mounted) showMessage(context, 'Saved $fileName.csv');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final columns = table.columns;

    DataCell cell(Object? value, int column, {bool bold = false}) => DataCell(
      Text(
        ReportTable.display(value, columns[column].kind),
        style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null,
      ),
    );

    return SectionCard(
      title: table.title,
      trailing: IconButton(
        tooltip: 'Download CSV',
        icon: const Icon(Icons.download_outlined),
        onPressed: table.rows.isEmpty ? null : () => _downloadCsv(context),
      ),
      children: [
        if (table.rows.isEmpty)
          Text(
            'Nothing in this period.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingTextStyle: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              columnSpacing: 24,
              horizontalMargin: 0,
              dataRowMinHeight: 36,
              dataRowMaxHeight: 52,
              columns: [
                for (final column in columns)
                  DataColumn(
                    label: Text(column.label),
                    numeric: column.isNumeric,
                  ),
              ],
              rows: [
                for (final row in table.rows)
                  DataRow(
                    cells: [
                      for (var c = 0; c < columns.length; c++)
                        cell(c < row.length ? row[c] : null, c),
                    ],
                  ),
                if (table.totals != null)
                  DataRow(
                    color: WidgetStatePropertyAll(
                      theme.colorScheme.surfaceContainerHighest,
                    ),
                    cells: [
                      for (var c = 0; c < columns.length; c++)
                        cell(
                          c < table.totals!.length ? table.totals![c] : null,
                          c,
                          bold: true,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        if (table.note != null) ...[
          const SizedBox(height: 8),
          Text(table.note!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}
