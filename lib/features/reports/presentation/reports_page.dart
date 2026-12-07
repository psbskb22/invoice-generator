import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/gst/financial_year.dart';
import '../../../core/layout/window_size.dart';
import '../../../core/services/file_export_service.dart';
import '../../business/domain/business.dart';
import '../../documents/data/document_repository.dart';
import '../../payments/data/payment_repository.dart';
import '../data/report_loader.dart';
import '../domain/ageing_report.dart';
import '../domain/gst_report.dart';
import '../domain/report_data.dart';
import '../domain/report_period.dart';
import '../domain/report_table.dart';
import '../domain/report_tables.dart';
import '../domain/sales_report.dart';
import 'report_table_card.dart';

enum ReportKind {
  sales('Sales'),
  receivables('Receivables'),
  gstr1('GSTR-1'),
  gstr3b('GSTR-3B');

  const ReportKind(this.label);
  final String label;

  bool get isGst => this == gstr1 || this == gstr3b;
}

/// Which part of the financial year a report covers: the whole year, a
/// quarter (1–4) or a month (Apr = 1 … Mar = 12).
typedef _Span = ({String kind, int index});

/// Sales, receivables and GST summaries, each exportable to Excel and CSV.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final _loader = ReportLoader(
    sessionGet<DocumentRepository>(),
    sessionGet<PaymentRepository>(),
  );
  late final _query = LiveQuery(
    () => _loader.load(currentBusiness()),
    triggers: _loader.triggers,
  );

  /// The widest the reports get, wide enough for most GST tables.
  static const _maxWidth = 1200.0;

  var _kind = ReportKind.sales;
  var _financialYear = FinancialYear.of(DateTime.now());
  _Span _span = (kind: 'year', index: 0);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  ReportPeriod get _period => switch (_span.kind) {
    'quarter' => ReportPeriod.quarter(_financialYear, _span.index),
    'month' => ReportPeriod.financialYear(
      _financialYear,
    ).months[_span.index - 1],
    _ => ReportPeriod.financialYear(_financialYear),
  };

  List<ReportTable> _tables(ReportData data) {
    final period = _period;
    return switch (_kind) {
      ReportKind.sales => ReportTables.sales(
        SalesSummary.of(data, period),
        MonthlySales.over(data, period),
        CustomerSales.ranked(data, period),
      ),
      ReportKind.receivables => ReportTables.ageing(
        AgeingReport.of(data, DateTime.now()),
      ),
      ReportKind.gstr1 => ReportTables.gstr1(Gstr1.of(data, period)),
      ReportKind.gstr3b => ReportTables.gstr3b(Gstr3b.of(data, period)),
    };
  }

  String get _fileStem => _kind == ReportKind.receivables
      ? 'Receivables_${DateTime.now().toIso8601String().substring(0, 10)}'
      : '${_kind.label}_${_period.slug}';

  Future<void> _exportExcel(List<ReportTable> tables) async {
    final fileName = '$_fileStem.xlsx';
    final saved = await JustDi.get<FileExportService>().save(
      Uint8List.fromList(ReportTable.toXlsx(tables)),
      fileName: fileName,
      mimeType: FileExportService.xlsxMimeType,
    );
    if (saved && mounted) showMessage(context, 'Saved $fileName');
  }

  /// Financial years with documents, plus the current one, newest first.
  List<String> _years(ReportData data) {
    final years = {
      FinancialYear.of(DateTime.now()),
      for (final d in [...data.invoices, ...data.creditNotes])
        FinancialYear.of(d.document.issueDate),
    }.toList()..sort((a, b) => b.compareTo(a));
    return years;
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<ReportData?>(
      signal: _query.data,
      builder: (context, data, _) {
        final tables = data == null ? const <ReportTable>[] : _tables(data);
        return Scaffold(
          appBar: AppBar(
            title: const Text('Reports'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: FilledButton.tonalIcon(
                  onPressed: data == null ? null : () => _exportExcel(tables),
                  icon: const Icon(Icons.table_view_outlined),
                  label: const Text('Excel'),
                ),
              ),
            ],
          ),
          body: data == null
              ? const Center(child: CircularProgressIndicator())
              : LayoutBuilder(
                  builder: (context, constraints) => ListView(
                    // Centred and at most _maxWidth wide on big screens,
                    // still scrolling from anywhere in the page.
                    padding: EdgeInsets.symmetric(
                      horizontal: math.max(
                        16,
                        (constraints.maxWidth - _maxWidth) / 2,
                      ),
                      vertical: 16,
                    ),
                    children: [
                      _controls(data),
                      const SizedBox(height: 16),
                      if (_kind.isGst &&
                          data.business.registration != GstRegistration.regular)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _Note(
                            data.business.registration ==
                                    GstRegistration.composition
                                ? 'Composition businesses file CMP-08 and '
                                      'GSTR-4 rather than these returns; the '
                                      'figures are for reference.'
                                : 'Your business is not registered for GST, '
                                      'so there is nothing to file.',
                          ),
                        ),
                      for (final table in tables) ...[
                        ReportTableCard(
                          table: table,
                          fileName: '${_fileStem}_${table.title}'.replaceAll(
                            ' ',
                            '-',
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ],
                  ),
                ),
        );
      },
    );
  }

  Widget _controls(ReportData data) {
    final years = _years(data);
    final months = ReportPeriod.financialYear(_financialYear).months;
    final theme = Theme.of(context);
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // Four labelled segments do not fit a phone.
        if (WindowSize.of(context).isCompact)
          _Select<ReportKind>(
            value: _kind,
            groups: [
              [for (final kind in ReportKind.values) (kind, kind.label)],
            ],
            onChanged: (kind) => setState(() => _kind = kind),
          )
        else
          SegmentedButton<ReportKind>(
            showSelectedIcon: false,
            segments: [
              for (final kind in ReportKind.values)
                ButtonSegment(value: kind, label: Text(kind.label)),
            ],
            selected: {_kind},
            onSelectionChanged: (selected) =>
                setState(() => _kind = selected.single),
          ),
        if (_kind == ReportKind.receivables)
          Text(
            'As of ${Dates.medium(DateTime.now())}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else ...[
          _Select<String>(
            value: years.contains(_financialYear)
                ? _financialYear
                : years.first,
            groups: [
              [for (final year in years) (year, 'FY $year')],
            ],
            onChanged: (year) => setState(() => _financialYear = year),
          ),
          _Select<_Span>(
            value: _span,
            groups: [
              [((kind: 'year', index: 0), 'Whole year')],
              [
                for (final (q, label) in const [
                  (1, 'Apr–Jun'),
                  (2, 'Jul–Sep'),
                  (3, 'Oct–Dec'),
                  (4, 'Jan–Mar'),
                ])
                  ((kind: 'quarter', index: q), 'Q$q ($label)'),
              ],
              [
                for (var m = 1; m <= months.length; m++)
                  ((kind: 'month', index: m), months[m - 1].label),
              ],
            ],
            onChanged: (span) => setState(() => _span = span),
          ),
        ],
      ],
    );
  }
}

/// An outlined button showing the current choice that opens a menu of the
/// others, the same height and outline as the segmented button beside it.
class _Select<T> extends StatelessWidget {
  const _Select({
    required this.value,
    required this.groups,
    required this.onChanged,
  });

  final T value;

  /// The choices and their labels, with a divider between groups.
  final List<List<(T, String)>> groups;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final label = groups
        .expand((group) => group)
        .firstWhere((choice) => choice.$1 == value)
        .$2;
    return MenuAnchor(
      menuChildren: [
        for (var g = 0; g < groups.length; g++) ...[
          if (g > 0) const Divider(height: 9),
          for (final (choice, text) in groups[g])
            MenuItemButton(
              onPressed: () => onChanged(choice),
              leadingIcon: Icon(
                Icons.check,
                size: 18,
                // Kept in place so the labels line up.
                color: choice == value ? null : Colors.transparent,
              ),
              child: Text(text),
            ),
        ],
      ],
      builder: (context, controller, _) => OutlinedButton.icon(
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
        icon: const Icon(Icons.expand_more, size: 18),
        iconAlignment: IconAlignment.end,
        label: Text(label),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(
              Icons.info_outline,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: theme.colorScheme.onSecondaryContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
