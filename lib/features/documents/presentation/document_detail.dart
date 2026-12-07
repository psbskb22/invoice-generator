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
import '../../payments/domain/payment.dart';
import '../../payments/presentation/invoice_payments_panel.dart';
import '../../recurring/presentation/schedule_dialog.dart';
import '../data/document_repository.dart';
import '../domain/document.dart';
import '../pdf/printable_document.dart';
import 'document_routes.dart';
import 'pdf/pdf_actions.dart';
import 'widgets/document_view.dart';

typedef _Detail = ({
  Document? document,
  List<Payment> payments,
  List<Document> creditNotes,
  Document? related,
});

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
  late final _query = LiveQuery<_Detail>(
    _load,
    triggers: [_repository.revision, _payments.revision],
  );

  Future<_Detail> _load() async {
    final document = await _repository.byId(widget.id);
    if (document == null) {
      return (
        document: null,
        payments: const <Payment>[],
        creditNotes: const <Document>[],
        related: null,
      );
    }
    final invoice = document.type == DocumentType.invoice;
    final relatedId = document.relatedId;
    return (
      document: document,
      payments: invoice
          ? await _payments.list(documentId: document.id)
          : const <Payment>[],
      creditNotes: invoice
          ? await _repository.creditNotesFor(document.id)
          : const <Document>[],
      related: relatedId == null ? null : await _repository.byId(relatedId),
    );
  }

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
    try {
      final issued = await _repository.issue(document, currentBusiness());
      if (mounted) {
        showMessage(context, '${widget.type.label} ${issued.number} issued');
      }
    } on IssueRejected catch (rejected) {
      if (mounted) showMessage(context, rejected.message, error: true);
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

  Future<void> _convert(Document quote) async {
    final invoice = await _repository.convertQuote(quote, currentBusiness());
    if (!mounted) return;
    showMessage(context, 'Invoice drafted from ${quote.number}');
    context.go('${DocumentType.invoice.path}/${invoice.id}/edit');
  }

  Future<void> _repeat(Document invoice) async {
    final profile = await repeatInvoice(context, invoice);
    if (profile != null && mounted) context.go('/recurring/${profile.id}');
  }

  PrintableDocument _printable(_Detail data) {
    final document = data.document!;
    final balance = InvoicePaymentsPanel.balanceOf(
      document,
      data.payments,
      data.creditNotes,
    );
    return PrintableDocument.of(
      document,
      currentBusiness(),
      paidPaise: balance.paidPaise,
      creditedPaise: balance.creditedPaise,
      related: data.related,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<_Detail?>(
      signal: _query.data,
      builder: (context, data, _) {
        final back = ListDetailLayout.isSplit(context)
            ? null
            : BackButton(onPressed: () => context.go(_base));
        final document = data?.document;
        if (data == null || document == null) {
          return Scaffold(
            appBar: AppBar(automaticallyImplyLeading: false, leading: back),
            body: data == null
                ? const Center(child: CircularProgressIndicator())
                : EmptyState(
                    icon: Icons.search_off,
                    title:
                        'This ${widget.type.label.toLowerCase()} no longer '
                        'exists',
                  ),
          );
        }
        final payments = data.payments;
        final isInvoice = document.type == DocumentType.invoice;
        final isQuote = document.type == DocumentType.quote;
        final issued = document.status == DocumentStatus.issued;
        final convertible =
            isQuote && (issued || document.status == DocumentStatus.accepted);
        final balance = InvoicePaymentsPanel.balanceOf(
          document,
          payments,
          data.creditNotes,
        );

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
              if (convertible)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilledButton(
                    onPressed: () => _convert(document),
                    child: const Text('Convert to invoice'),
                  ),
                ),
              PopupMenuButton<String>(
                onSelected: (action) => switch (action) {
                  'print' => PdfActions.print(context, _printable(data)),
                  'export' => PdfActions.export(context, _printable(data)),
                  'duplicate' => _duplicate(document),
                  'credit' => context.go(
                    '${DocumentType.creditNote.path}/new?invoice=${document.id}',
                  ),
                  'repeat' => _repeat(document),
                  'accepted' => _repository.setStatus(
                    document,
                    DocumentStatus.accepted,
                    currentBusiness(),
                  ),
                  'declined' => _repository.setStatus(
                    document,
                    DocumentStatus.declined,
                    currentBusiness(),
                  ),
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
                  if (isInvoice && issued) ...[
                    const PopupMenuItem(
                      value: 'credit',
                      child: Text('Issue a credit note'),
                    ),
                    const PopupMenuItem(
                      value: 'repeat',
                      child: Text('Repeat on a schedule'),
                    ),
                  ],
                  if (isQuote && issued) ...[
                    const PopupMenuItem(
                      value: 'accepted',
                      child: Text('Mark accepted'),
                    ),
                    const PopupMenuItem(
                      value: 'declined',
                      child: Text('Mark declined'),
                    ),
                  ],
                  if (!document.isDraft &&
                      document.status != DocumentStatus.voided &&
                      document.status != DocumentStatus.converted)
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
            balance: balance,
            header: _Header.isNeeded(document) ? _Header(data: data) : null,
          ),
        );
      },
    );
  }
}

/// What sits above the document: the documents it links to, and an
/// invoice's payments.
class _Header extends StatelessWidget {
  const _Header({required this.data});

  final _Detail data;

  static bool isNeeded(Document document) =>
      document.relatedId != null ||
      document.recurringId != null ||
      InvoiceBalance.tracks(document);

  @override
  Widget build(BuildContext context) {
    final document = data.document!;
    final related = data.related;
    final links = [
      if (related != null)
        _Link(
          icon: switch (document.type) {
            DocumentType.creditNote => Icons.receipt_long_outlined,
            DocumentType.quote => Icons.receipt_long_outlined,
            DocumentType.invoice => Icons.request_quote_outlined,
          },
          label: switch (document.type) {
            DocumentType.creditNote => 'Against invoice',
            DocumentType.quote => 'Invoiced as',
            DocumentType.invoice => 'From quote',
          },
          document: related,
        ),
      if (document.recurringId != null)
        ListTile(
          leading: const Icon(Icons.event_repeat_outlined),
          title: const Text('Made by a recurring schedule'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go('/recurring/${document.recurringId}'),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (links.isNotEmpty) ...[
          Card(
            margin: EdgeInsets.zero,
            child: Column(children: links),
          ),
          const SizedBox(height: 16),
        ],
        if (InvoiceBalance.tracks(document))
          InvoicePaymentsPanel(
            invoice: document,
            payments: data.payments,
            creditNotes: data.creditNotes,
          ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({
    required this.icon,
    required this.label,
    required this.document,
  });

  final IconData icon;
  final String label;
  final Document document;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text('$label ${document.number ?? 'draft'}'),
      subtitle: Text(
        '${Dates.medium(document.issueDate)} · '
        '${Money.format(document.totalPaise)}',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go('${document.type.path}/${document.id}'),
    );
  }
}
