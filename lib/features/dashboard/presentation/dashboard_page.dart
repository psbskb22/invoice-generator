import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/theme.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/financial_year.dart';
import '../../../core/layout/window_size.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../documents/presentation/widgets/document_status_chip.dart';
import '../../payments/data/payment_repository.dart';
import '../../payments/presentation/remind_button.dart';
import '../../reports/data/report_loader.dart';
import '../../reports/domain/ageing_report.dart';
import '../../reports/domain/report_data.dart';
import '../../reports/domain/report_period.dart';
import '../../reports/domain/sales_report.dart';

/// How the business is doing: this month and year, what is owed and
/// overdue, sales by month, best customers and the latest invoices.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _loader = ReportLoader(
    sessionGet<DocumentRepository>(),
    sessionGet<PaymentRepository>(),
  );
  late final _query = LiveQuery(
    () => _loader.load(currentBusiness()),
    triggers: _loader.triggers,
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(currentBusiness().displayName),
        actions: [
          if (!WindowSize.of(context).isCompact) ...[
            OutlinedButton(
              onPressed: () => context.go('/quotes/new'),
              child: const Text('New quote'),
            ),
            const SizedBox(width: 8),
          ],
          FilledButton.icon(
            onPressed: () => context.go('/invoices/new'),
            icon: const Icon(Icons.add),
            label: const Text('Invoice'),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SignalBuilder<ReportData?>(
        signal: _query.data,
        builder: (context, data, _) {
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (data.invoices.isEmpty && data.all.isEmpty) {
            return const _Welcome();
          }
          return _Overview(data: data, today: DateTime.now());
        },
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.data, required this.today});

  final ReportData data;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final financialYear = FinancialYear.of(today);
    final year = ReportPeriod.financialYear(financialYear);
    final month = ReportPeriod.month(today.year, today.month);
    final thisMonth = SalesSummary.of(data, month);
    final thisYear = SalesSummary.of(data, year);
    final ageing = AgeingReport.of(data, today);
    final colors = Theme.of(context).extension<StatusColors>()!;

    final figures = [
      _Figure(
        label: 'Sales this month',
        value: Money.format(thisMonth.net.total),
        detail:
            '${thisMonth.invoices.count} '
            '${thisMonth.invoices.count == 1 ? 'invoice' : 'invoices'}',
      ),
      _Figure(
        label: 'Sales FY $financialYear',
        value: Money.format(thisYear.net.total),
        detail: 'Tax ${Money.format(thisYear.net.tax)}',
      ),
      _Figure(
        label: 'Collected this month',
        value: Money.format(thisMonth.collectedPaise),
        detail: 'FY ${Money.format(thisYear.collectedPaise)}',
      ),
      _Figure(
        label: 'Outstanding',
        value: Money.format(ageing.totalPaise),
        detail: ageing.overduePaise > 0
            ? '${Money.format(ageing.overduePaise)} overdue'
            : 'Nothing overdue',
        detailColor: ageing.overduePaise > 0 ? colors.overdue : colors.paid,
        onTap: () => context.go('/invoices'),
      ),
    ];

    final chart = SectionCard(
      title: 'Sales and collections, FY $financialYear',
      children: [
        SizedBox(
          height: 260,
          child: _SalesChart(MonthlySales.over(data, year)),
        ),
      ],
    );
    final overdue = _OverdueCard(invoices: ageing.overdue.take(5).toList());
    final customers = _TopCustomers(
      customers: CustomerSales.ranked(data, year, limit: 5),
    );
    final recent = _RecentInvoices(data: data);

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 1000;
        const gap = SizedBox(height: 16, width: 16);
        return PageListView(
          maxWidth: 1400,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final perRow = box.maxWidth >= 900
                    ? 4
                    : box.maxWidth >= 480
                    ? 2
                    : 1;
                final width = (box.maxWidth - 16 * (perRow - 1)) / perRow;
                return Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final figure in figures)
                      SizedBox(width: width, child: figure),
                  ],
                );
              },
            ),
            gap,
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(children: [chart, gap, recent]),
                  ),
                  gap,
                  Expanded(
                    flex: 2,
                    child: Column(children: [overdue, gap, customers]),
                  ),
                ],
              )
            else ...[
              chart,
              gap,
              overdue,
              gap,
              customers,
              gap,
              recent,
            ],
          ],
        );
      },
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.detail,
    this.detailColor,
    this.onTap,
  });

  final String label;
  final String value;
  final String detail;
  final Color? detailColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                style: theme.textTheme.bodySmall?.copyWith(color: detailColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Net sales and collections for each month of the year, side by side.
class _SalesChart extends StatelessWidget {
  const _SalesChart(this.months);

  final List<MonthlySales> months;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final sales = theme.colorScheme.primary;
    final collected = colors.paid;
    final highest = months.fold(0, (top, m) {
      final larger = m.salesPaise > m.collectedPaise
          ? m.salesPaise
          : m.collectedPaise;
      return larger > top ? larger : top;
    });
    // Four gridlines at a round step: ₹25K, ₹50K, ₹1L…
    final step = _roundStep(highest <= 0 ? 100000 : highest / 4);
    // A little headroom above the tallest bar.
    final steps = highest <= 0 ? 1 : (highest * 1.05 / step).ceil();
    final maxY = step * steps;
    final label = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return Column(
      children: [
        Expanded(
          child: BarChart(
            BarChartData(
              maxY: maxY,
              minY: 0,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) => FlLine(
                  color: theme.colorScheme.outlineVariant,
                  strokeWidth: 0.6,
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 52,
                    interval: step,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(Money.compact(value.round()), style: label),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        months[value.toInt()].shortLabel,
                        style: label,
                      ),
                    ),
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => theme.colorScheme.inverseSurface,
                  getTooltipItem: (group, _, rod, rodIndex) => BarTooltipItem(
                    '${months[group.x].month.label}\n'
                    '${rodIndex == 0 ? 'Sales' : 'Collected'} '
                    '${Money.format(rod.toY.round())}',
                    TextStyle(color: theme.colorScheme.onInverseSurface),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < months.length; i++)
                  BarChartGroupData(
                    x: i,
                    barsSpace: 3,
                    barRods: [
                      for (final (value, color) in [
                        (months[i].salesPaise, sales),
                        (months[i].collectedPaise, collected),
                      ])
                        BarChartRodData(
                          toY: (value < 0 ? 0 : value).toDouble(),
                          color: color,
                          width: 9,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          children: [
            _Legend(color: sales, label: 'Sales (net of credit notes)'),
            _Legend(color: collected, label: 'Collected'),
          ],
        ),
      ],
    );
  }
}

/// The smallest 1, 2, 2.5 or 5 × 10ⁿ paise at or above [rough].
double _roundStep(double rough) {
  var magnitude = 1.0;
  while (magnitude * 10 <= rough) {
    magnitude *= 10;
  }
  for (final factor in const [1, 2, 2.5, 5, 10]) {
    if (magnitude * factor >= rough) return magnitude * factor;
  }
  return magnitude * 10;
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _OverdueCard extends StatelessWidget {
  const _OverdueCard({required this.invoices});

  /// The most overdue first.
  final List<UnpaidInvoice> invoices;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    return SectionCard(
      title: 'Overdue',
      trailing: TextButton(
        onPressed: () => context.go('/reports'),
        child: const Text('Ageing'),
      ),
      children: [
        if (invoices.isEmpty)
          Text(
            'Nothing overdue. Well done!',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        for (final entry in invoices)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              entry.invoice.party?.name ?? 'No customer',
              overflow: TextOverflow.ellipsis,
            ),
            // Only the days in red, so the card is not a wall of it.
            subtitle: Text.rich(
              TextSpan(
                text: '${entry.invoice.number} · ',
                children: [
                  TextSpan(
                    text:
                        '${entry.daysOverdue} '
                        '${entry.daysOverdue == 1 ? 'day' : 'days'} overdue',
                    style: TextStyle(color: colors.overdue),
                  ),
                ],
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Money.format(entry.balance.balancePaise),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(width: 8),
                RemindButton(
                  invoice: entry.invoice,
                  balance: entry.balance,
                  compact: true,
                ),
              ],
            ),
            onTap: () => context.go('/invoices/${entry.invoice.id}'),
          ),
      ],
    );
  }
}

class _TopCustomers extends StatelessWidget {
  const _TopCustomers({required this.customers});

  final List<CustomerSales> customers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = customers.isEmpty ? 1 : customers.first.salesPaise;
    return SectionCard(
      title: 'Top customers this year',
      children: [
        if (customers.isEmpty)
          Text('No sales yet this year.', style: theme.textTheme.bodyMedium),
        for (final customer in customers)
          InkWell(
            onTap: customer.customerId == null
                ? null
                : () => context.go('/customers/${customer.customerId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          customer.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(Money.format(customer.salesPaise)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: top <= 0
                        ? 0
                        : (customer.salesPaise / top).clamp(0.0, 1.0),
                    minHeight: 4,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentInvoices extends StatelessWidget {
  const _RecentInvoices({required this.data});

  final ReportData data;

  @override
  Widget build(BuildContext context) {
    final recent = [
      for (final document in data.all.values)
        if (document.type == DocumentType.invoice) document,
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return SectionCard(
      title: 'Latest invoices',
      trailing: TextButton(
        onPressed: () => context.go('/invoices'),
        child: const Text('All invoices'),
      ),
      children: [
        if (recent.isEmpty) const Text('No invoices yet.'),
        for (final invoice in recent.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              invoice.party?.name ?? 'No customer',
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              '${invoice.number ?? 'Draft'} · ${Dates.medium(invoice.issueDate)}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Money.format(invoice.totalPaise),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(width: 12),
                DocumentStateChip(invoice, balance: data.balanceOf(invoice)),
              ],
            ),
            onTap: () => context.go('/invoices/${invoice.id}'),
          ),
      ],
    );
  }
}

/// First run: what to do to get to a first invoice.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget step(IconData icon, String title, String text, String path) =>
        ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(text),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(path),
        );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(24),
          children: [
            Text('Welcome!', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              'Three steps to your first GST invoice.',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Column(
                children: [
                  step(
                    Icons.storefront_outlined,
                    'Check your business details',
                    'GSTIN, address, UPI ID and bank account for the PDF.',
                    '/settings',
                  ),
                  step(
                    Icons.people_outline,
                    'Add a customer',
                    'Their GSTIN and state set the tax for you.',
                    '/customers',
                  ),
                  step(
                    Icons.receipt_long_outlined,
                    'Create an invoice',
                    'Issue it, then share the PDF with its UPI QR code.',
                    '/invoices/new',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
