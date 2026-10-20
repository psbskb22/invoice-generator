import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme.dart';
import '../../../app/widgets/common.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../documents/domain/document.dart';
import '../../documents/presentation/widgets/document_status_chip.dart';
import '../domain/invoice_balance.dart';
import '../domain/payment.dart';
import 'receipt_actions.dart';
import 'record_payment_dialog.dart';
import 'remind_button.dart';

/// An issued invoice's payments: what is paid and due, recording a
/// payment, reminding the customer, and the receipts.
class InvoicePaymentsPanel extends StatelessWidget {
  const InvoicePaymentsPanel({
    super.key,
    required this.invoice,
    required this.payments,
  });

  final Document invoice;

  /// Payments against [invoice], newest first.
  final List<Payment> payments;

  Future<void> _record(BuildContext context) async {
    final payment = await showRecordPaymentDialog(context, invoice);
    if (payment != null && context.mounted) {
      showMessage(
        context,
        '${Money.format(payment.amountPaise)} recorded as '
        '${payment.receiptNumber}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final paid = payments.fold(0, (sum, p) => sum + p.amountPaise);
    final balance = InvoiceBalance.of(invoice, paidPaise: paid);
    final days = balance.daysOverdue(DateTime.now());

    Widget figure(String label, int paise, {Color? color}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          Money.format(paise),
          style: theme.textTheme.titleMedium?.copyWith(color: color),
        ),
      ],
    );

    return SectionCard(
      title: 'Payments',
      trailing: DocumentStateChip(invoice, paidPaise: paid),
      children: [
        Wrap(
          spacing: 32,
          runSpacing: 12,
          children: [
            figure('Total', balance.totalPaise),
            figure('Paid', paid),
            figure(
              'Balance due',
              balance.balancePaise,
              color: days > 0 ? colors.overdue : null,
            ),
          ],
        ),
        if (days > 0) ...[
          const SizedBox(height: 8),
          Text(
            '$days ${days == 1 ? 'day' : 'days'} overdue',
            style: theme.textTheme.bodySmall?.copyWith(color: colors.overdue),
          ),
        ],
        if (!balance.isSettled) ...[
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () => _record(context),
                icon: const Icon(Icons.add),
                label: const Text('Record payment'),
              ),
              RemindButton(invoice: invoice, balance: balance),
            ],
          ),
        ],
        if (payments.isNotEmpty) ...[
          const Divider(height: 32),
          for (final payment in payments)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(iconFor(payment.method)),
              title: Text(Money.format(payment.amountPaise)),
              subtitle: Text(
                [
                  payment.receiptNumber ?? 'Receipt',
                  Dates.medium(payment.date),
                  payment.method.label,
                  ?payment.reference,
                ].join(' · '),
              ),
              trailing: IconButton(
                tooltip: 'Receipt PDF',
                icon: const Icon(Icons.receipt_outlined),
                onPressed: () => showReceiptPdf(
                  context,
                  receiptFor(payment, invoice, payments),
                ),
              ),
              onTap: () => context.go('/payments/${payment.id}'),
            ),
        ],
      ],
    );
  }
}
