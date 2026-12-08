import 'package:material_ui/material_ui.dart';

import '../../../../app/widgets/common.dart';
import '../../../../core/format/dates.dart';
import '../../../../core/format/money.dart';
import '../../../../core/gst/gst_calculator.dart';
import '../../../../core/gst/gst_rates.dart';
import '../../../../core/gst/indian_state.dart';
import '../../../../core/layout/window_size.dart';
import '../../../business/domain/business.dart';
import '../../../payments/domain/invoice_balance.dart';
import '../../data/document_repository.dart';
import '../../domain/document.dart';
import '../document_routes.dart';
import 'document_status_chip.dart';
import 'totals_panel.dart';

/// A read-only, on-screen rendering of a document.
class DocumentView extends StatelessWidget {
  const DocumentView({
    super.key,
    required this.document,
    required this.business,
    this.balance,
    this.header,
  });

  final Document document;
  final Business business;

  /// An issued invoice's balance, for its status.
  final InvoiceBalance? balance;

  /// Shown above the document, e.g. its payments.
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totals = DocumentRepository.totalsFor(document, business);
    final party = document.party;
    final placeOfSupply = IndianState.byCode(document.placeOfSupply);
    final wide = WindowSize.of(context).index >= WindowSize.medium.index;

    final muted = theme.colorScheme.onSurfaceVariant;
    // Who it is for, its number and state, and what it comes to.
    final summary = Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.type == DocumentType.invoice &&
                                totals.mode == TaxMode.none
                            ? 'Bill of supply'
                            : document.type.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        party?.name ?? 'No customer',
                        style: theme.textTheme.titleLarge,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            document.number ?? 'Draft',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                          DocumentStateChip(document, balance: balance),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Total',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Money.format(document.totalPaise),
                      style: theme.textTheme.headlineSmall,
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 32),
            Wrap(
              spacing: 32,
              runSpacing: 12,
              children: [
                _Fact('Date', Dates.medium(document.issueDate)),
                if (document.dueDate != null)
                  _Fact(
                    document.type.dueLabel,
                    Dates.medium(document.dueDate!),
                  ),
                if (placeOfSupply != null)
                  _Fact(
                    'Place of supply',
                    '${placeOfSupply.name} (${placeOfSupply.code})',
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    return PageListView(
      children: [
        summary,
        const SizedBox(height: 16),
        if (header != null) ...[header!, const SizedBox(height: 16)],
        SectionCard(
          title: 'Bill to',
          children: [
            if (party == null)
              Text('No customer yet', style: theme.textTheme.bodyMedium)
            else ...[
              Text(party.name, style: theme.textTheme.titleMedium),
              if (party.gstin != null) Text('GSTIN ${party.gstin}'),
              for (final line in party.address.lines) Text(line),
              if (party.shippingAddress != null) ...[
                const SizedBox(height: 8),
                Text('Ship to', style: theme.textTheme.labelMedium),
                for (final line in party.shippingAddress!.lines) Text(line),
              ],
            ],
            if (document.reverseCharge) ...[
              const SizedBox(height: 8),
              Text(
                'Tax payable on reverse charge: Yes',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Items',
          children: [
            if (document.lines.isEmpty)
              Text('No items yet', style: theme.textTheme.bodyMedium),
            for (var i = 0; i < document.lines.length; i++) ...[
              if (i > 0) const Divider(height: 20),
              _LineSummary(
                index: i + 1,
                line: document.lines[i],
                amounts: totals.lines[i],
                wide: wide,
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: SectionCard(
              title: 'Totals',
              children: [
                TotalsPanel(
                  totals: totals,
                  placeOfSupply: document.placeOfSupply,
                ),
              ],
            ),
          ),
        ),
        if (document.notes != null || document.terms != null) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Notes and terms',
            children: [
              if (document.notes != null) Text(document.notes!),
              if (document.notes != null && document.terms != null)
                const SizedBox(height: 12),
              if (document.terms != null)
                Text(document.terms!, style: theme.textTheme.bodySmall),
            ],
          ),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.titleSmall),
      ],
    );
  }
}

class _LineSummary extends StatelessWidget {
  const _LineSummary({
    required this.index,
    required this.line,
    required this.amounts,
    required this.wide,
  });

  final int index;
  final DocumentLine line;
  final LineAmounts amounts;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantity = line.quantity == line.quantity.roundToDouble()
        ? line.quantity.toStringAsFixed(0)
        : '${line.quantity}';
    final detail = [
      '$quantity ${line.unit} × ${Money.format(line.ratePaise)}',
      if (line.discountBp > 0) 'less ${GstRates.label(line.discountBp)}',
      'GST ${GstRates.label(line.gstRateBp)}',
      if (line.hsnSac != null) 'HSN/SAC ${line.hsnSac}',
    ].join(' · ');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 28,
          child: Text('$index.', style: theme.textTheme.bodyMedium),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(line.description, style: theme.textTheme.bodyLarge),
              Text(
                detail,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(Money.format(amounts.total), style: theme.textTheme.bodyLarge),
            if (wide && amounts.tax > 0)
              Text(
                'incl. ${Money.format(amounts.tax)} tax',
                style: theme.textTheme.bodySmall,
              ),
          ],
        ),
      ],
    );
  }
}
