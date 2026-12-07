import 'package:material_ui/material_ui.dart';

import '../../../../core/format/amount_in_words.dart';
import '../../../../core/format/money.dart';
import '../../../../core/gst/gst_calculator.dart';
import '../../../../core/gst/indian_state.dart';

/// Taxable value, taxes, round-off and the grand total of a document.
class TotalsPanel extends StatelessWidget {
  const TotalsPanel({
    super.key,
    required this.totals,
    required this.placeOfSupply,
    this.showWords = true,
  });

  final DocumentTotals totals;
  final String? placeOfSupply;
  final bool showWords;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stateTax = IndianState.byCode(placeOfSupply)?.stateTaxLabel ?? 'SGST';

    Widget row(String label, int paise, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? theme.textTheme.titleMedium
                  : theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
            ),
          ),
          Text(
            Money.format(paise),
            style: strong
                ? theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  )
                : theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (totals.discount > 0) ...[
          row(
            totals.pricesIncludeTax ? 'Subtotal incl. GST' : 'Subtotal',
            totals.gross,
          ),
          row('Discount', -totals.discount),
        ],
        row(
          totals.mode == TaxMode.none ? 'Amount' : 'Taxable value',
          totals.taxable,
        ),
        if (totals.mode == TaxMode.intraState) ...[
          row('CGST', totals.cgst),
          row(stateTax, totals.sgst),
        ],
        if (totals.mode == TaxMode.interState) row('IGST', totals.igst),
        if (totals.roundOff != 0) row('Round off', totals.roundOff),
        const Divider(height: 24),
        row('Total', totals.grandTotal, strong: true),
        if (totals.reverseCharge && totals.tax > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Tax of ${Money.format(totals.tax)} is payable by the recipient '
              'under reverse charge.',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (showWords) ...[
          const SizedBox(height: 8),
          Text(
            AmountInWords.rupees(totals.grandTotal),
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
