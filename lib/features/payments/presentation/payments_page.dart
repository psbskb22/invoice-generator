import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/list_detail_layout.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/data/json.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../../core/gst/financial_year.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../documents/presentation/pdf/pdf_actions.dart';
import '../data/payment_repository.dart';
import '../domain/payment.dart';
import '../pdf/receipt_pdf.dart';
import 'receipt_actions.dart';

/// Payments received, newest first, and the selected receipt beside them.
class PaymentsPage extends StatelessWidget {
  const PaymentsPage({super.key, this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return ListDetailLayout(
      list: _PaymentList(selectedId: selectedId),
      detail: selectedId == null
          ? null
          : _PaymentDetail(key: ValueKey(selectedId), id: selectedId!),
      emptyDetail: const EmptyState(
        icon: Icons.receipt_outlined,
        title: 'Select a payment',
        message: 'Its receipt opens here.',
      ),
    );
  }
}

typedef _Payments = ({List<Payment> payments, Map<String, Document> invoices});

class _PaymentList extends StatefulWidget {
  const _PaymentList({required this.selectedId});

  final String? selectedId;

  @override
  State<_PaymentList> createState() => _PaymentListState();
}

class _PaymentListState extends State<_PaymentList> {
  final _payments = sessionGet<PaymentRepository>();
  final _documents = sessionGet<DocumentRepository>();
  final _search = Signal('');
  late final _query = LiveQuery(
    () async => (
      payments: await _payments.list(),
      invoices: {
        for (final invoice in await _documents.list(type: DocumentType.invoice))
          invoice.id: invoice,
      },
    ),
    triggers: [_payments.revision, _documents.revision],
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  bool _matches(Payment payment, Document? invoice, String query) =>
      query.isEmpty ||
      [
        payment.receiptNumber,
        payment.reference,
        invoice?.number,
        invoice?.party?.name,
      ].any((field) => field?.toLowerCase().contains(query) ?? false);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Payments'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              hint: 'Search receipt, invoice or customer',
              onChanged: (value) => _search.value = value,
            ),
          ),
          Expanded(
            child: SignalBuilder<_Payments?>(
              signal: _query.data,
              builder: (context, data, _) => SignalBuilder<String>(
                signal: _search,
                builder: (context, search, _) {
                  if (data == null) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return _list(data, search.trim().toLowerCase());
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(_Payments data, String query) {
    final (:payments, :invoices) = data;
    if (payments.isEmpty) {
      return EmptyState(
        icon: Icons.payments_outlined,
        title: 'No payments yet',
        message: 'Record a payment from an issued invoice.',
        action: FilledButton.tonal(
          onPressed: () => context.go('/invoices'),
          child: const Text('Go to invoices'),
        ),
      );
    }
    final shown = [
      for (final payment in payments)
        if (_matches(payment, invoices[payment.documentId], query)) payment,
    ];
    final theme = Theme.of(context);
    return ListView.builder(
      itemCount: shown.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) return _Received(payments: payments);
        final payment = shown[index - 1];
        final invoice = invoices[payment.documentId];
        return ListTile(
          selected: payment.id == widget.selectedId,
          leading: Icon(iconFor(payment.method)),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  invoice?.party?.name ?? 'Unknown customer',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(Money.format(payment.amountPaise)),
            ],
          ),
          subtitle: Text(
            [
              payment.receiptNumber ?? 'Receipt',
              Dates.medium(payment.date),
              invoice?.number ?? 'deleted invoice',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: () => context.go('/payments/${payment.id}'),
        );
      },
    );
  }
}

/// Received this month and this financial year.
class _Received extends StatelessWidget {
  const _Received({required this.payments});

  final List<Payment> payments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = Json.dateOnly(DateTime.now());
    final financialYear = FinancialYear.of(today);
    var month = 0, year = 0;
    for (final payment in payments) {
      if (FinancialYear.of(payment.date) == financialYear) {
        year += payment.amountPaise;
        if (payment.date.year == today.year &&
            payment.date.month == today.month) {
          month += payment.amountPaise;
        }
      }
    }

    Widget figure(String label, int paise) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(Money.format(paise), style: theme.textTheme.titleMedium),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Wrap(
        spacing: 32,
        runSpacing: 8,
        children: [
          figure('This month', month),
          figure('FY $financialYear', year),
        ],
      ),
    );
  }
}

typedef _Receipt = ({
  Payment? payment,
  Document? invoice,
  List<Payment> others,
});

class _PaymentDetail extends StatefulWidget {
  const _PaymentDetail({super.key, required this.id});

  final String id;

  @override
  State<_PaymentDetail> createState() => _PaymentDetailState();
}

class _PaymentDetailState extends State<_PaymentDetail> {
  final _payments = sessionGet<PaymentRepository>();
  final _documents = sessionGet<DocumentRepository>();
  late final _query = LiveQuery<_Receipt>(() async {
    final payment = await _payments.byId(widget.id);
    if (payment == null) {
      return (payment: null, invoice: null, others: const <Payment>[]);
    }
    return (
      payment: payment,
      invoice: await _documents.byId(payment.documentId),
      others: await _payments.list(documentId: payment.documentId),
    );
  }, triggers: [_payments.revision, _documents.revision]);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _delete(Payment payment) async {
    final ok = await confirm(
      context,
      title: 'Remove this payment?',
      message:
          'The invoice will show ${Money.format(payment.amountPaise)} as due '
          'again. Receipt ${payment.receiptNumber} is not reused.',
      action: 'Remove',
      destructive: true,
    );
    if (!ok) return;
    await _payments.delete(payment);
    if (mounted) context.go('/payments');
  }

  @override
  Widget build(BuildContext context) {
    final back = ListDetailLayout.isSplit(context)
        ? null
        : BackButton(onPressed: () => context.go('/payments'));
    return SignalBuilder<_Receipt?>(
      signal: _query.data,
      builder: (context, data, _) {
        final payment = data?.payment;
        final invoice = data?.invoice;
        if (data == null || payment == null || invoice == null) {
          return Scaffold(
            appBar: AppBar(automaticallyImplyLeading: false, leading: back),
            body: data == null
                ? const Center(child: CircularProgressIndicator())
                : const EmptyState(
                    icon: Icons.search_off,
                    title: 'This payment no longer exists',
                  ),
          );
        }
        final receipt = receiptFor(payment, invoice, data.others);
        Future<void> print() => PdfActions.printPdf(
          context,
          build: () => ReceiptPdf.build(receipt),
          name: 'Receipt ${receipt.number}',
        );
        Future<void> export() => PdfActions.exportPdf(
          context,
          build: () => ReceiptPdf.build(receipt),
          fileName: receipt.fileName,
        );

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: back,
            title: Text(receipt.number),
            actions: [
              IconButton(
                tooltip: 'Receipt PDF',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => showReceiptPdf(context, receipt),
              ),
              PopupMenuButton<String>(
                onSelected: (action) => switch (action) {
                  'print' => print(),
                  'export' => export(),
                  'delete' => _delete(payment),
                  _ => null,
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'print', child: Text('Print')),
                  PopupMenuItem(
                    value: 'export',
                    child: Text(PdfActions.exportLabel),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Remove payment'),
                  ),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SectionCard(
                title: 'Received from ${invoice.party?.name ?? 'customer'}',
                children: [
                  Text(
                    receipt.amount,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(receipt.amountInWords),
                  const SizedBox(height: 16),
                  for (final (label, value) in receipt.facts)
                    _Row(label, value),
                  if (payment.notes != null) _Row('Notes', payment.notes!),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Against invoice',
                trailing: TextButton(
                  onPressed: () => context.go('/invoices/${invoice.id}'),
                  child: const Text('Open invoice'),
                ),
                children: [
                  for (final (label, value) in receipt.invoiceRows)
                    _Row(label, value),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
