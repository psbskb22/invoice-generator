import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/fields.dart';
import '../../../core/format/money.dart';
import '../../documents/domain/document.dart';
import '../data/payment_repository.dart';
import '../domain/payment.dart';

/// Records a payment against [invoice]; returns it, or `null` if
/// cancelled.
Future<Payment?> showRecordPaymentDialog(
  BuildContext context,
  Document invoice,
) async {
  final payment = await sessionGet<PaymentRepository>().newPayment(invoice);
  if (!context.mounted) return null;
  return showResponsiveDialog<Payment>(
    context,
    maxHeight: 540,
    builder: (context) => _RecordPayment(invoice: invoice, draft: payment),
  );
}

class _RecordPayment extends StatefulWidget {
  const _RecordPayment({required this.invoice, required this.draft});

  final Document invoice;

  /// Today, for the whole balance.
  final Payment draft;

  @override
  State<_RecordPayment> createState() => _RecordPaymentState();
}

class _RecordPaymentState extends State<_RecordPayment> {
  final _formKey = GlobalKey<FormState>();
  final _payments = sessionGet<PaymentRepository>();
  final _reference = TextEditingController();
  final _notes = TextEditingController();
  late int? _amount = widget.draft.amountPaise;
  late DateTime _date = widget.draft.date;
  PaymentMethod _method = PaymentMethod.upi;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _reference.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _record() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final recorded = await _payments.record(
        Payment(
          id: widget.draft.id,
          documentId: widget.invoice.id,
          customerId: widget.invoice.customerId,
          date: _date,
          amountPaise: _amount ?? 0,
          method: _method,
          reference: _reference.text,
          notes: _notes.text,
          createdAt: DateTime.now(),
        ),
        widget.invoice,
        currentBusiness(),
      );
      if (mounted) Navigator.pop(context, recorded);
    } on PaymentRejected catch (rejected) {
      setState(() {
        _error = rejected.message;
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: const CloseButton(),
        title: Text('Payment for ${widget.invoice.number}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saving ? null : _record,
              child: const Text('Record'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              '${widget.invoice.party?.name ?? 'No customer'} · '
              'balance due ${Money.format(widget.draft.amountPaise)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MoneyFormField(
                    label: 'Amount received',
                    paise: _amount,
                    required: true,
                    onChanged: (value) => _amount = value,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: DateFormField(
                    label: 'Date',
                    date: _date,
                    firstDate: widget.invoice.issueDate,
                    onChanged: (date) => setState(() => _date = date!),
                  ),
                ),
              ],
            ),
            gap,
            DropdownButtonFormField<PaymentMethod>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Paid by'),
              items: [
                for (final method in PaymentMethod.values)
                  DropdownMenuItem(value: method, child: Text(method.label)),
              ],
              onChanged: (method) => setState(() => _method = method!),
            ),
            gap,
            TextFormField(
              controller: _reference,
              decoration: InputDecoration(
                labelText: 'Reference (optional)',
                helperText: switch (_method) {
                  PaymentMethod.upi => 'UPI transaction ID',
                  PaymentMethod.cheque => 'Cheque number',
                  PaymentMethod.bankTransfer => 'UTR or bank reference',
                  _ => null,
                },
              ),
            ),
            gap,
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                alignLabelWithHint: true,
              ),
            ),
            if (_error != null) ...[
              gap,
              Text(
                _error!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
