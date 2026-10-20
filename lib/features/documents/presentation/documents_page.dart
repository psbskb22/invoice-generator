import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/list_detail_layout.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../payments/data/payment_repository.dart';
import '../../payments/domain/invoice_balance.dart';
import '../../payments/domain/payment.dart';
import '../../payments/presentation/invoice_payments_panel.dart';
import '../data/document_repository.dart';
import '../domain/document.dart';
import '../pdf/printable_document.dart';
import 'document_routes.dart';
import 'pdf/pdf_actions.dart';
import 'widgets/document_status_chip.dart';
import 'widgets/document_view.dart';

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
  Map<String, int> paid,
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
    final paid = await _payments.paidByDocument();
    final today = DateTime.now();
    bool byPayment(Document document) {
      final state = InvoiceBalance.of(
        document,
        paidPaise: paid[document.id] ?? 0,
      ).state(today);
      return switch (filter) {
        _Filter.unpaid => state != PaymentState.paid,
        _Filter.overdue => state == PaymentState.overdue,
        _Filter.paid => state == PaymentState.paid,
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
      paid: paid,
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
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
              onPressed: () => context.go('${type.path}/new'),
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
            // Wraps rather than scrolls: a mouse cannot drag a row along.
            builder: (context, filter, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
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
                final (:documents, :clashes, :paid) = data;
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
                    Expanded(child: _list(documents, paid)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<Document> documents, Map<String, int> paid) {
    final type = widget.type;
    if (documents.isEmpty) {
      return _search.value.isEmpty && _filter.value == _Filter.all
          ? EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No ${type.pluralLabel.toLowerCase()} yet',
              message: type == DocumentType.invoice
                  ? 'Create your first GST invoice in under a minute.'
                  : null,
              action: FilledButton.icon(
                onPressed: () => context.go('${type.path}/new'),
                icon: const Icon(Icons.add),
                label: Text('New ${type.label.toLowerCase()}'),
              ),
            )
          : const EmptyState(icon: Icons.search_off, title: 'Nothing matches');
    }
    return ListView.builder(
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
                DocumentStateChip(document, paidPaise: paid[document.id] ?? 0),
              ],
            ),
          ),
          onTap: () => context.go('${type.path}/${document.id}'),
        );
      },
    );
  }
}

/// One document with its actions.
class DocumentDetail extends StatefulWidget {
  const DocumentDetail({super.key, required this.type, required this.id});

  final DocumentType type;
  final String id;

  @override
  State<DocumentDetail> createState() => _DocumentDetailState();
}

class _DocumentDetailState extends State<DocumentDetail> {
  final _repository = sessionGet<DocumentRepository>();
  final _payments = sessionGet<PaymentRepository>();
  late final _query = LiveQuery(() async {
    final document = await _repository.byId(widget.id);
    return (
      document: document,
      payments: document == null
          ? const <Payment>[]
          : await _payments.list(documentId: document.id),
    );
  }, triggers: [_repository.revision, _payments.revision]);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String get _base => widget.type.path;

  Future<void> _issue(Document document) async {
    if (document.party == null || document.lines.isEmpty) {
      showMessage(
        context,
        'Add a customer and at least one item first.',
        error: true,
      );
      context.go('$_base/${document.id}/edit');
      return;
    }
    final issued = await _repository.issue(document, currentBusiness());
    if (mounted) {
      showMessage(context, '${widget.type.label} ${issued.number} issued');
    }
  }

  Future<void> _void(Document document, List<Payment> payments) async {
    if (payments.isNotEmpty) {
      showMessage(
        context,
        'This invoice has payments. Remove them before voiding it.',
        error: true,
      );
      return;
    }
    final ok = await confirm(
      context,
      title: 'Void ${document.number}?',
      message:
          'It stays in your records with its number, marked void. '
          'This cannot be undone.',
      action: 'Void',
      destructive: true,
    );
    if (ok) await _repository.voidDocument(document, currentBusiness());
  }

  Future<void> _delete(Document document) async {
    final ok = await confirm(
      context,
      title: 'Delete this draft?',
      message:
          'Drafts have no number yet, so nothing is lost from your series.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await _repository.deleteDraft(document);
    if (mounted) context.go(_base);
  }

  Future<void> _duplicate(Document document) async {
    final copy = await _repository.save(
      _repository.duplicate(document, currentBusiness()),
      currentBusiness(),
    );
    if (mounted) context.go('$_base/${copy.id}/edit');
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<({Document? document, List<Payment> payments})?>(
      signal: _query.data,
      builder: (context, data, _) {
        final back = ListDetailLayout.isSplit(context)
            ? null
            : BackButton(onPressed: () => context.go(_base));
        final document = data?.document;
        final payments = data?.payments ?? const <Payment>[];
        if (document == null) {
          return Scaffold(
            appBar: AppBar(automaticallyImplyLeading: false, leading: back),
            body: const Center(child: CircularProgressIndicator()),
          );
        }
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: back,
            title: Text(
              document.number ?? 'Draft ${widget.type.label.toLowerCase()}',
            ),
            actions: [
              IconButton(
                tooltip: 'View PDF (Ctrl+P)',
                icon: const Icon(Icons.picture_as_pdf_outlined),
                onPressed: () => context.go('$_base/${document.id}/pdf'),
              ),
              if (document.isDraft) ...[
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => context.go('$_base/${document.id}/edit'),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilledButton(
                    onPressed: () => _issue(document),
                    child: const Text('Issue'),
                  ),
                ),
              ],
              PopupMenuButton<String>(
                onSelected: (action) => switch (action) {
                  'print' => PdfActions.print(
                    context,
                    _printable(document, payments),
                  ),
                  'export' => PdfActions.export(
                    context,
                    _printable(document, payments),
                  ),
                  'duplicate' => _duplicate(document),
                  'void' => _void(document, payments),
                  'delete' => _delete(document),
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
                    value: 'duplicate',
                    child: Text('Duplicate'),
                  ),
                  if (!document.isDraft &&
                      document.status != DocumentStatus.voided)
                    const PopupMenuItem(value: 'void', child: Text('Void')),
                  if (document.isDraft)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete draft'),
                    ),
                ],
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: DocumentView(
            document: document,
            business: currentBusiness(),
            paidPaise: payments.fold(0, (sum, p) => sum + p.amountPaise),
            header: InvoiceBalance.tracks(document)
                ? InvoicePaymentsPanel(invoice: document, payments: payments)
                : null,
          ),
        );
      },
    );
  }

  PrintableDocument _printable(Document document, List<Payment> payments) =>
      PrintableDocument.of(
        document,
        currentBusiness(),
        paidPaise: payments.fold(0, (sum, p) => sum + p.amountPaise),
      );
}
