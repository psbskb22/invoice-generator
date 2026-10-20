import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../payments/domain/invoice_balance.dart';
import '../../domain/document.dart';

/// A small coloured label for a document's status.
class DocumentStatusChip extends StatelessWidget {
  const DocumentStatusChip(this.status, {super.key});

  final DocumentStatus status;

  static String labelOf(DocumentStatus status) => switch (status) {
    DocumentStatus.draft => 'Draft',
    DocumentStatus.issued => 'Issued',
    DocumentStatus.accepted => 'Accepted',
    DocumentStatus.declined => 'Declined',
    DocumentStatus.converted => 'Invoiced',
    DocumentStatus.voided => 'Void',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final color = switch (status) {
      DocumentStatus.draft || DocumentStatus.converted => colors.draft,
      DocumentStatus.issued => theme.colorScheme.primary,
      DocumentStatus.accepted => colors.paid,
      DocumentStatus.declined || DocumentStatus.voided => colors.overdue,
    };
    return StatusLabel(label: labelOf(status), color: color);
  }
}

/// What to show for [document]: for an issued invoice, where it stands
/// with payments (unpaid, partly paid, paid, overdue); otherwise its
/// status.
class DocumentStateChip extends StatelessWidget {
  const DocumentStateChip(
    this.document, {
    super.key,
    this.paidPaise = 0,
    this.today,
  });

  final Document document;
  final int paidPaise;

  /// Defaults to now; tests pass a fixed day.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    if (!InvoiceBalance.tracks(document)) {
      return DocumentStatusChip(document.status);
    }
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final state = InvoiceBalance.of(
      document,
      paidPaise: paidPaise,
    ).state(today ?? DateTime.now());
    return StatusLabel(
      label: state.label,
      color: switch (state) {
        PaymentState.paid => colors.paid,
        PaymentState.partlyPaid => colors.pending,
        PaymentState.overdue => colors.overdue,
        PaymentState.unpaid => theme.colorScheme.primary,
      },
    );
  }
}

/// A rounded, tinted label.
class StatusLabel extends StatelessWidget {
  const StatusLabel({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
