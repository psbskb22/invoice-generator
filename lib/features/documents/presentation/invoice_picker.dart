import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../data/document_repository.dart';
import '../domain/document.dart';

/// Lets the user choose one of their issued invoices, e.g. to credit it.
Future<Document?> pickInvoice(BuildContext context, {required String title}) =>
    showResponsiveDialog<Document>(
      context,
      maxHeight: 640,
      builder: (context) => _InvoicePicker(title: title),
    );

class _InvoicePicker extends StatefulWidget {
  const _InvoicePicker({required this.title});

  final String title;

  @override
  State<_InvoicePicker> createState() => _InvoicePickerState();
}

class _InvoicePickerState extends State<_InvoicePicker> {
  late final Future<List<Document>> _invoices = sessionGet<DocumentRepository>()
      .list(type: DocumentType.invoice, statuses: {DocumentStatus.issued});
  var _search = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(leading: const CloseButton(), title: Text(widget.title)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              hint: 'Search number or customer',
              autofocus: true,
              onChanged: (value) =>
                  setState(() => _search = value.trim().toLowerCase()),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Document>>(
              future: _invoices,
              builder: (context, snapshot) {
                final invoices = snapshot.data;
                if (invoices == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final shown = [
                  for (final invoice in invoices)
                    if (_search.isEmpty ||
                        (invoice.number?.toLowerCase().contains(_search) ??
                            false) ||
                        (invoice.party?.name.toLowerCase().contains(_search) ??
                            false))
                      invoice,
                ];
                if (shown.isEmpty) {
                  return EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: invoices.isEmpty
                        ? 'No issued invoices yet'
                        : 'Nothing matches',
                  );
                }
                return ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (context, index) {
                    final invoice = shown[index];
                    return ListTile(
                      title: Text(invoice.party?.name ?? 'No customer'),
                      subtitle: Text(
                        '${invoice.number} · ${Dates.medium(invoice.issueDate)}',
                      ),
                      trailing: Text(Money.format(invoice.totalPaise)),
                      onTap: () => Navigator.pop(context, invoice),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
