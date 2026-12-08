import 'dart:ui' show PointerDeviceKind;

import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/list_detail_layout.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../payments/data/payment_repository.dart';
import '../../payments/domain/invoice_balance.dart';
import '../data/document_repository.dart';
import '../domain/document.dart';
import 'document_detail.dart';
import 'document_routes.dart';
import 'invoice_picker.dart';
import 'widgets/document_status_chip.dart';

/// Invoices, quotes or credit notes: the list, and the selected one beside it.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key, required this.type, this.selectedId});

  final DocumentType type;
  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return ListDetailLayout(
      list: _DocumentList(type: type, selectedId: selectedId),
      detail: selectedId == null
          ? null
          : DocumentDetail(
              key: ValueKey(selectedId),
              type: type,
              id: selectedId!,
            ),
      emptyDetail: EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Select ${_article(type)} ${type.label.toLowerCase()}',
        message: 'It opens here.',
      ),
    );
  }
}

String _article(DocumentType type) => type == DocumentType.invoice ? 'an' : 'a';

enum _Filter {
  all('All'),
  drafts('Drafts'),
  issued('Issued'),
  unpaid('Unpaid'),
  overdue('Overdue'),
  paid('Paid'),
  voided('Void');

  const _Filter(this.label);
  final String label;

  /// Invoices filter by payment; quotes and credit notes by status.
  static List<_Filter> forType(DocumentType type) =>
      type == DocumentType.invoice
      ? const [all, drafts, unpaid, overdue, paid, voided]
      : const [all, drafts, issued, voided];
}

typedef _Listing = ({
  List<Document> documents,
  Set<String> clashes,
  Map<String, InvoiceBalance> balances,
});

class _DocumentList extends StatefulWidget {
  const _DocumentList({required this.type, required this.selectedId});

  final DocumentType type;
  final String? selectedId;

  @override
  State<_DocumentList> createState() => _DocumentListState();
}

class _DocumentListState extends State<_DocumentList> {
  final _repository = sessionGet<DocumentRepository>();
  final _payments = sessionGet<PaymentRepository>();
  final _search = Signal('');
  final _filter = Signal(_Filter.all);
  late final _query = LiveQuery(
    _load,
    triggers: [_repository.revision, _payments.revision, _search, _filter],
  );

  Future<_Listing> _load() async {
    final filter = _filter.value;
    final statuses = switch (filter) {
      _Filter.all => null,
      _Filter.drafts => {DocumentStatus.draft},
      _Filter.issued => {
        DocumentStatus.issued,
        DocumentStatus.accepted,
        DocumentStatus.declined,
        DocumentStatus.converted,
      },
      _Filter.unpaid ||
      _Filter.overdue ||
      _Filter.paid => {DocumentStatus.issued},
      _Filter.voided => {DocumentStatus.voided},
    };
    final documents = await _repository.list(
      type: widget.type,
      statuses: statuses,
    );
    final balances = await _payments.balances(documents);
    final today = DateTime.now();
    bool byPayment(Document document) {
      final state = balances[document.id]!.state(today);
      return switch (filter) {
        _Filter.unpaid => !state.isSettled,
        _Filter.overdue => state == PaymentState.overdue,
        _Filter.paid => state.isSettled,
        _ => true,
      };
    }

    final query = _search.value.trim().toLowerCase();
    final matching = [
      for (final document in documents)
        if (byPayment(document) &&
            (query.isEmpty ||
                (document.number?.toLowerCase().contains(query) ?? false) ||
                (document.party?.name.toLowerCase().contains(query) ?? false)))
          document,
    ];
    return (
      documents: matching,
      clashes: await _repository.clashingNumbers(widget.type),
      balances: balances,
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// A credit note starts from the invoice it credits.
  Future<void> _create() async {
    final type = widget.type;
    if (type != DocumentType.creditNote) {
      context.go('${type.path}/new');
      return;
    }
    final invoice = await pickInvoice(context, title: 'Credit which invoice?');
    if (invoice != null && mounted) {
      context.go('${type.path}/new?invoice=${invoice.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.type;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(type.pluralLabel),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('New'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              hint: 'Search number or customer',
              onChanged: (value) => _search.value = value,
            ),
          ),
          SignalBuilder<_Filter>(
            signal: _filter,
            // One row that scrolls on narrow screens, by mouse too.
            builder: (context, filter, _) => ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: PointerDeviceKind.values.toSet(),
                scrollbars: false,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  spacing: 8,
                  children: [
                    for (final option in _Filter.forType(widget.type))
                      ChoiceChip(
                        label: Text(option.label),
                        selected: filter == option,
                        onSelected: (_) => _filter.value = option,
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SignalBuilder<_Listing?>(
              signal: _query.data,
              builder: (context, data, _) {
                if (data == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                final (:documents, :clashes, :balances) = data;
                return Column(
                  children: [
                    if (clashes.isNotEmpty)
                      MaterialBanner(
                        leading: const Icon(Icons.warning_amber_outlined),
                        content: Text(
                          'Two devices issued the same number: ${clashes.join(', ')}. '
                          'Void one and issue it again to renumber it.',
                        ),
                        actions: const [SizedBox.shrink()],
                      ),
                    Expanded(child: _list(documents, balances)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Document> documents, Map<String, InvoiceBalance> balances) {
    final type = widget.type;
    if (documents.isEmpty) {
      return _search.value.isEmpty && _filter.value == _Filter.all
          ? EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No ${type.pluralLabel.toLowerCase()} yet',
              message: switch (type) {
                DocumentType.invoice =>
                  'Create your first GST invoice in under a minute.',
                DocumentType.quote =>
                  'Send a quote, then turn it into an invoice in one tap.',
                DocumentType.creditNote =>
                  'Credit an invoice for returns, discounts or mistakes.',
              },
              action: FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: Text('New ${type.label.toLowerCase()}'),
              ),
            )
          : const EmptyState(icon: Icons.search_off, title: 'Nothing matches');
    }
    return ListView.builder(
      padding: ListDetailLayout.listPadding,
      itemCount: documents.length,
      itemBuilder: (context, index) {
        final document = documents[index];
        return ListTile(
          selected: document.id == widget.selectedId,
          title: Row(
            children: [
              Expanded(
                child: Text(
                  document.party?.name ?? 'No customer',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Text(Money.format(document.totalPaise)),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${document.number ?? 'Draft'} · ${Dates.medium(document.issueDate)}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DocumentStateChip(document, balance: balances[document.id]),
              ],
            ),
          ),
          onTap: () => context.go('${type.path}/${document.id}'),
        );
      },
    );
  }
}
