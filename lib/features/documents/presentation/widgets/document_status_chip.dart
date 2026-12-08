import 'package:material_ui/material_ui.dart';

import '../../../../app/theme.dart';
import '../../../../core/data/json.dart';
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
/// with payments and credit notes; for a quote past its validity, that it
/// has expired; otherwise its status.
class DocumentStateChip extends StatelessWidget {
  const DocumentStateChip(this.document, {super.key, this.balance, this.today});

  final Document document;

  /// The invoice's balance; `null` counts nothing paid.
  final InvoiceBalance? balance;

  /// Defaults to now; tests pass a fixed day.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.extension<StatusColors>()!;
    final now = today ?? DateTime.now();
    if (isExpiredQuote(document, now)) {
      return StatusLabel(label: 'Expired', color: colors.overdue);
    }
    if (!InvoiceBalance.tracks(document)) {
      return DocumentStatusChip(document.status);
    }
    final state = (balance ?? InvoiceBalance.of(document, paidPaise: 0)).state(
      now,
    );
    return StatusLabel(
      label: state.label,
      color: switch (state) {
        PaymentState.paid => colors.paid,
        PaymentState.credited => colors.draft,
        PaymentState.partlyPaid => colors.pending,
        PaymentState.overdue => colors.overdue,
        PaymentState.unpaid => theme.colorScheme.primary,
      },
    );
  }

  /// An issued quote whose "valid until" date has passed.
  static bool isExpiredQuote(Document document, DateTime today) {
    final validUntil = document.dueDate;
    return document.type == DocumentType.quote &&
        document.status == DocumentStatus.issued &&
        validUntil != null &&
        Json.dateOnly(today).isAfter(validUntil);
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
        borderRadius: const BorderRadius.all(Radius.circular(999)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
