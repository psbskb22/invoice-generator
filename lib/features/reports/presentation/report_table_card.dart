import 'dart:convert';
import 'dart:typed_data';

import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/widgets/common.dart';
import '../../../core/services/file_export_service.dart';
import '../domain/report_table.dart';

/// A report table on screen: as wide as its card, scrolling sideways when it
/// is wider, with its totals, note and a CSV download.
class ReportTableCard extends StatelessWidget {
  const ReportTableCard({
    super.key,
    required this.table,
    required this.fileName,
  });

  final ReportTable table;

  /// CSV file name without the extension.
  final String fileName;

  static const _rowHeight = 44.0;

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
    final scheme = theme.colorScheme;
    final columns = table.columns;
    // Figures of equal width, so amounts line up down a column.
    final data = theme.textTheme.bodyMedium?.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    DataCell cell(Object? value, int column, {bool bold = false}) => DataCell(
      Text(
        ReportTable.display(value, columns[column].kind),
        style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null,
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(table.title, style: theme.textTheme.titleSmall),
                ),
                IconButton(
                  tooltip: 'Download CSV',
                  icon: const Icon(Icons.download_outlined),
                  onPressed: table.rows.isEmpty
                      ? null
                      : () => _downloadCsv(context),
                ),
              ],
            ),
          ),
          if (table.rows.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Text(
                'Nothing in this period.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  // At least as wide as the card; the spare width goes to
                  // the label column.
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: DataTable(
                    headingRowHeight: _rowHeight,
                    headingTextStyle: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: scheme.onSurfaceVariant,
                    ),
                    headingRowColor: WidgetStatePropertyAll(
                      scheme.surfaceContainer,
                    ),
                    dataTextStyle: data,
                    dataRowMinHeight: _rowHeight,
                    dataRowMaxHeight: _rowHeight,
                    columnSpacing: 32,
                    horizontalMargin: 16,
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
                            scheme.surfaceContainerHigh,
                          ),
                          cells: [
                            for (var c = 0; c < columns.length; c++)
                              cell(
                                c < table.totals!.length
                                    ? table.totals![c]
                                    : null,
                                c,
                                bold: true,
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          if (table.note != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Text(
                table.note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
