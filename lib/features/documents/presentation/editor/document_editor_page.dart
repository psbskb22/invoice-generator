import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../app/session_access.dart';
import '../../../../app/widgets/common.dart';
import '../../../../app/widgets/fields.dart';
import '../../../../app/widgets/live_query.dart';
import '../../../../core/format/dates.dart';
import '../../../../core/format/money.dart';
import '../../../../core/gst/gst_calculator.dart';
import '../../../../core/gst/indian_state.dart';
import '../../../../core/layout/window_size.dart';
import '../../../business/domain/business.dart';
import '../../../customers/data/customer_repository.dart';
import '../../../customers/domain/customer.dart';
import '../../../items/data/item_repository.dart';
import '../../../items/domain/item.dart';
import '../../../items/presentation/item_form.dart';
import '../../data/document_repository.dart';
import '../../domain/document.dart';
import '../../pdf/pdf_template.dart';
import '../../pdf/printable_document.dart';
import '../document_routes.dart';
import '../pdf/document_pdf_page.dart';
import '../pdf/document_pdf_preview.dart';
import '../widgets/totals_panel.dart';
import 'customer_picker.dart';
import 'line_editor.dart';

/// Creates a document or edits a draft.
class DocumentEditorPage extends StatefulWidget {
  const DocumentEditorPage({
    super.key,
    required this.type,
    this.id,
    this.customerId,
    this.againstId,
  });

  final DocumentType type;

  /// The draft to edit; `null` starts a new one.
  final String? id;

  /// Customer to start a new document for.
  final String? customerId;

  /// The invoice a new credit note is against.
  final String? againstId;

  @override
  State<DocumentEditorPage> createState() => _DocumentEditorPageState();
}

class _DocumentEditorPageState extends State<DocumentEditorPage> {
  /// Whether large windows show the PDF beside the form; kept while the
  /// app runs.
  static var _showPreview = true;

  final _formKey = GlobalKey<FormState>();
  final _documents = sessionGet<DocumentRepository>();
  final _customers = sessionGet<CustomerRepository>();
  final _items = sessionGet<ItemRepository>();
  final Business _business = currentBusiness();
  late final _lookups = LiveQuery(
    () async => (await _customers.list(), await _items.list()),
    triggers: [_customers.revision, _items.revision],
  );

  Document? _draft;

  /// The invoice this credit note is against.
  Document? _against;
  String? _error;
  bool _dirty = false;
  bool _busy = false;

  bool get _isNew => widget.id == null;
  String get _base => widget.type.path;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _lookups.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = widget.id;
    if (id != null) {
      final document = await _documents.byId(id);
      final relatedId = document?.type == DocumentType.creditNote
          ? document?.relatedId
          : null;
      final against = relatedId == null
          ? null
          : await _documents.byId(relatedId);
      if (!mounted) return;
      setState(() {
        _against = against;
        if (document == null) {
          _error = 'This ${widget.type.label.toLowerCase()} no longer exists.';
        } else if (!document.isDraft) {
          _error =
              'Issued documents cannot be edited. Duplicate it, or void '
              'it and issue a corrected one.';
        } else {
          _draft = document;
        }
      });
      return;
    }
    final againstId = widget.againstId;
    if (widget.type == DocumentType.creditNote) {
      final invoice = againstId == null
          ? null
          : await _documents.byId(againstId);
      if (!mounted) return;
      setState(() {
        if (invoice == null || invoice.status != DocumentStatus.issued) {
          _error = 'Open an issued invoice and choose Issue a credit note.';
        } else {
          _against = invoice;
          _draft = _documents.creditNoteFor(invoice, _business);
        }
      });
      return;
    }
    final customerId = widget.customerId;
    final customer = customerId == null
        ? null
        : await _customers.byId(customerId);
    final draft = _documents.newDraft(
      widget.type,
      _business,
      customer: customer,
    );
    setState(() => _draft = draft.copyWith(lines: [_emptyLine()]));
  }

  DocumentLine _emptyLine() {
    final previous = _draft?.lines.isNotEmpty == true
        ? _draft!.lines.last
        : null;
    return DocumentLine(
      id: const Uuid().v4(),
      description: '',
      gstRateBp: previous?.gstRateBp ?? 1800,
    );
  }

  void _change(Document document) => setState(() {
    _draft = document;
    _dirty = true;
  });

  void _selectCustomer(Customer customer) => _change(
    _draft!.copyWith(
      customerId: customer.id,
      party: DocumentRepository.partyFor(customer),
      placeOfSupply: customer.stateCode ?? _business.stateCode,
    ),
  );

  void _updateLine(DocumentLine line) => _change(
    _draft!.copyWith(
      lines: [for (final l in _draft!.lines) l.id == line.id ? line : l],
    ),
  );

  void _removeLine(String id) => _change(
    _draft!.copyWith(
      lines: [
        for (final l in _draft!.lines)
          if (l.id != id) l,
      ],
    ),
  );

  Future<void> _saveLineAsItem(DocumentLine line) async {
    final item = await showItemForm(
      context,
      template: Item(
        id: _items.newId(),
        name: line.description.trim(),
        hsnSac: line.hsnSac?.isEmpty == true ? null : line.hsnSac,
        unit: line.unit,
        ratePaise: line.ratePaise,
        gstRateBp: line.gstRateBp,
        priceIncludesTax: _draft!.pricesIncludeTax,
        createdAt: DateTime.now(),
      ),
    );
    if (item == null || !mounted) return;
    _updateLine(
      DocumentLine(
        id: line.id,
        itemId: item.id,
        description: line.description,
        hsnSac: line.hsnSac,
        quantity: line.quantity,
        unit: line.unit,
        ratePaise: line.ratePaise,
        discountBp: line.discountBp,
        gstRateBp: line.gstRateBp,
      ),
    );
    showMessage(context, '${item.name} saved to items');
  }

  /// Trims text, drops untouched empty lines, stores blank codes as none.
  Document _cleaned(Document document) => document.copyWith(
    lines: [
      for (final line in document.lines)
        if (line.description.trim().isNotEmpty || line.ratePaise != 0)
          DocumentLine(
            id: line.id,
            itemId: line.itemId,
            description: line.description.trim(),
            hsnSac: line.hsnSac?.trim().isEmpty == true
                ? null
                : line.hsnSac?.trim(),
            quantity: line.quantity,
            unit: line.unit,
            ratePaise: line.ratePaise,
            discountBp: line.discountBp,
            gstRateBp: line.gstRateBp,
          ),
    ],
  );

  Future<void> _save({bool issue = false}) async {
    if (_busy) return;
    final document = _cleaned(_draft!);
    if (issue) {
      final problem = document.party == null
          ? 'Choose a customer first.'
          : document.lines.isEmpty
          ? 'Add at least one item.'
          : document.lines.any((l) => l.description.isEmpty)
          ? 'Every line needs a description.'
          : null;
      if (problem != null) {
        showMessage(context, problem, error: true);
        return;
      }
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);
    try {
      final saved = issue
          ? await _documents.issue(document, _business)
          : await _documents.save(document, _business);
      _dirty = false;
      if (!mounted) return;
      if (issue) {
        showMessage(context, '${widget.type.label} ${saved.number} issued');
      }
      context.go('$_base/${saved.id}');
    } on IssueRejected catch (rejected) {
      if (mounted) showMessage(context, rejected.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Toggles the side preview on large windows; elsewhere opens it.
  void _preview() {
    if (WindowSize.of(context) == WindowSize.large) {
      setState(() => _showPreview = !_showPreview);
      return;
    }
    final printable = PrintableDocument.of(
      _cleaned(_draft!),
      _business,
      related: _against,
    );
    showResponsiveDialog<void>(
      context,
      builder: (context) => Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: Text('Preview: ${printable.template.label}'),
        ),
        body: DocumentPdfPreview(printable: printable),
      ),
    );
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    return confirm(
      context,
      title: 'Discard changes?',
      message:
          'Your changes to this ${widget.type.label.toLowerCase()} are not saved.',
      action: 'Discard',
      destructive: true,
    );
  }

  Future<void> _close() async {
    if (!await _confirmDiscard() || !mounted) return;
    _dirty = false;
    context.go(_isNew ? _base : '$_base/${widget.id}');
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (_error != null || draft == null) {
      return Scaffold(
        appBar: AppBar(
          leading: CloseButton(onPressed: () => context.go(_base)),
        ),
        body: _error == null
            ? const Center(child: CircularProgressIndicator())
            : EmptyState(icon: Icons.edit_off_outlined, title: _error!),
      );
    }

    final totals = DocumentRepository.totalsFor(draft, _business);
    final large = WindowSize.of(context) == WindowSize.large;
    final sidePreview = large && _showPreview;
    final title = _isNew
        ? 'New ${widget.type.label.toLowerCase()}'
        : 'Edit draft';

    final form = SignalBuilder<(List<Customer>, List<Item>)?>(
      signal: _lookups.data,
      builder: (context, lookups, _) => _FormBody(
        document: draft,
        business: _business,
        against: _against,
        totals: totals,
        customers: lookups?.$1 ?? const [],
        items: lookups?.$2 ?? const [],
        enabled: !_busy,
        onChanged: _change,
        onCustomer: _selectCustomer,
        onLine: _updateLine,
        onRemoveLine: _removeLine,
        onAddLine: () =>
            _change(draft.copyWith(lines: [...draft.lines, _emptyLine()])),
        onSaveLineAsItem: _saveLineAsItem,
        summary: large ? null : _Summary(totals: totals, document: draft),
      ),
    );

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await _confirmDiscard() && context.mounted) {
          _dirty = false;
          context.go(_isNew ? _base : '$_base/${widget.id}');
        }
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
          const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
          const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
              _save(issue: true),
          const SingleActivator(LogicalKeyboardKey.enter, meta: true): () =>
              _save(issue: true),
          const SingleActivator(LogicalKeyboardKey.escape): _close,
          const SingleActivator(LogicalKeyboardKey.keyP, control: true):
              _preview,
          const SingleActivator(LogicalKeyboardKey.keyP, meta: true): _preview,
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            appBar: AppBar(
              leading: CloseButton(onPressed: _close),
              title: Text(title),
              actions: [
                IconButton(
                  tooltip: sidePreview
                      ? 'Hide preview (Ctrl+P)'
                      : 'Preview (Ctrl+P)',
                  isSelected: sidePreview,
                  icon: const Icon(Icons.preview_outlined),
                  selectedIcon: const Icon(Icons.preview),
                  onPressed: _preview,
                ),
                const SizedBox(width: 4),
                if (WindowSize.of(context).isCompact)
                  IconButton(
                    tooltip: 'Save draft (Ctrl+S)',
                    icon: const Icon(Icons.save_outlined),
                    onPressed: _busy ? null : _save,
                  )
                else
                  OutlinedButton(
                    onPressed: _busy ? null : _save,
                    child: const Text('Save draft'),
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _busy ? null : () => _save(issue: true),
                  child: const Text('Issue'),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: Form(
              key: _formKey,
              child: large
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 11,
                          child: sidePreview
                              ? Column(
                                  children: [
                                    Expanded(child: form),
                                    _TotalsBar(
                                      totals: totals,
                                      placeOfSupply: draft.placeOfSupply,
                                    ),
                                  ],
                                )
                              : form,
                        ),
                        const VerticalDivider(width: 1),
                        if (sidePreview)
                          Expanded(
                            flex: 9,
                            child: _PreviewPane(
                              printable: PrintableDocument.of(
                                _cleaned(draft),
                                _business,
                                related: _against,
                              ),
                              onTemplate: (template) => _change(
                                draft.copyWith(templateId: template.name),
                              ),
                              onClose: _preview,
                            ),
                          )
                        else
                          SizedBox(
                            width: 360,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.all(16),
                              child: _Summary(totals: totals, document: draft),
                            ),
                          ),
                      ],
                    )
                  : form,
            ),
          ),
        ),
      ),
    );
  }
}

/// Taxes and the total, kept in view under the form while the preview
/// takes the side panel.
class _TotalsBar extends StatelessWidget {
  const _TotalsBar({required this.totals, required this.placeOfSupply});

  final DocumentTotals totals;
  final String? placeOfSupply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stateTax = IndianState.byCode(placeOfSupply)?.stateTaxLabel ?? 'SGST';
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    Widget amount(String label, int paise) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: muted),
        const SizedBox(width: 6),
        Text(Money.format(paise), style: theme.textTheme.bodyMedium),
      ],
    );

    // A raised bar, like the cards, set off from the form by a line.
    return Material(
      color: theme.cardTheme.color ?? theme.colorScheme.surfaceContainer,
      shape: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 20,
                runSpacing: 4,
                children: [
                  amount(
                    totals.mode == TaxMode.none ? 'Amount' : 'Taxable value',
                    totals.taxable,
                  ),
                  if (totals.mode == TaxMode.intraState) ...[
                    amount('CGST', totals.cgst),
                    amount(stateTax, totals.sgst),
                  ],
                  if (totals.mode == TaxMode.interState)
                    amount('IGST', totals.igst),
                  if (totals.roundOff != 0)
                    amount('Round off', totals.roundOff),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Text('Total', style: muted),
            const SizedBox(width: 8),
            Text(
              Money.format(totals.grandTotal),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The live PDF beside the form, with its template.
class _PreviewPane extends StatelessWidget {
  const _PreviewPane({
    required this.printable,
    required this.onTemplate,
    required this.onClose,
  });

  final PrintableDocument printable;
  final ValueChanged<PdfTemplate> onTemplate;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Preview · ${printable.template.label}',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TemplateMenu(current: printable.template, onSelected: onTemplate),
              IconButton(
                tooltip: 'Hide preview',
                icon: const Icon(Icons.close),
                onPressed: onClose,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: DocumentPdfPreview(printable: printable)),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.totals, required this.document});

  final DocumentTotals totals;
  final Document document;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: totals.mode == TaxMode.none ? 'Bill of supply' : 'Summary',
      children: [
        TotalsPanel(totals: totals, placeOfSupply: document.placeOfSupply),
        if (totals.mode == TaxMode.none) ...[
          const SizedBox(height: 12),
          Text(
            'Your business is not set up to charge GST, so no tax is added.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

class _FormBody extends StatelessWidget {
  const _FormBody({
    required this.document,
    required this.business,
    required this.against,
    required this.totals,
    required this.customers,
    required this.items,
    required this.enabled,
    required this.onChanged,
    required this.onCustomer,
    required this.onLine,
    required this.onRemoveLine,
    required this.onAddLine,
    required this.onSaveLineAsItem,
    this.summary,
  });

  final Document document;
  final Business business;

  /// For a credit note, the invoice it credits; its customer is fixed.
  final Document? against;
  final DocumentTotals totals;
  final List<Customer> customers;
  final List<Item> items;
  final bool enabled;
  final ValueChanged<Document> onChanged;
  final ValueChanged<Customer> onCustomer;
  final ValueChanged<DocumentLine> onLine;
  final ValueChanged<String> onRemoveLine;
  final VoidCallback onAddLine;
  final ValueChanged<DocumentLine> onSaveLineAsItem;
  final Widget? summary;

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (against != null) ...[
          SectionCard(
            title: 'Against invoice',
            children: [
              Text(
                '${against!.number} dated ${Dates.medium(against!.issueDate)} '
                '· ${Money.format(against!.totalPaise)}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'The invoice lines are copied: change them to what you are '
                'crediting, such as returned quantities or a price cut.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          gap,
        ],
        SectionCard(
          title: 'Customer',
          children: [
            CustomerPicker(
              customers: customers,
              party: document.party,
              enabled: enabled && against == null,
              onSelected: onCustomer,
            ),
          ],
        ),
        gap,
        SectionCard(
          title: 'Details',
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                SizedBox(
                  width: 200,
                  child: DateFormField(
                    label: 'Date',
                    date: document.issueDate,
                    enabled: enabled,
                    onChanged: (date) =>
                        onChanged(document.copyWith(issueDate: date)),
                  ),
                ),
                if (document.type != DocumentType.creditNote)
                  SizedBox(
                    width: 200,
                    child: DateFormField(
                      label: document.type.dueLabel,
                      date: document.dueDate,
                      firstDate: document.issueDate,
                      clearable: true,
                      enabled: enabled,
                      onChanged: (date) => onChanged(
                        date == null
                            ? document.copyWith(clearDueDate: true)
                            : document.copyWith(dueDate: date),
                      ),
                    ),
                  ),
                if (business.registration.chargesGst)
                  SizedBox(
                    width: 300,
                    child: StateDropdownField(
                      label: 'Place of supply',
                      stateCode: document.placeOfSupply,
                      helperText: totals.mode == TaxMode.interState
                          ? 'Another state: IGST'
                          : 'Your state: CGST + SGST',
                      enabled: enabled,
                      onChanged: (code) =>
                          onChanged(document.copyWith(placeOfSupply: code)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rates include GST'),
              value: document.pricesIncludeTax,
              onChanged: enabled
                  ? (value) =>
                        onChanged(document.copyWith(pricesIncludeTax: value))
                  : null,
            ),
            if (business.registration.chargesGst &&
                document.type == DocumentType.invoice)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tax payable on reverse charge'),
                subtitle: const Text('The recipient pays the GST'),
                value: document.reverseCharge,
                onChanged: enabled
                    ? (value) =>
                          onChanged(document.copyWith(reverseCharge: value))
                    : null,
              ),
          ],
        ),
        gap,
        SectionCard(
          title: 'Items',
          children: [
            for (var i = 0; i < document.lines.length; i++) ...[
              LineEditor(
                key: ValueKey(document.lines[i].id),
                index: i + 1,
                line: document.lines[i],
                amounts: totals.lines[i],
                items: items,
                pricesIncludeTax: document.pricesIncludeTax,
                onChanged: onLine,
                onRemove: () => onRemoveLine(document.lines[i].id),
                onSaveAsItem:
                    document.lines[i].itemId == null &&
                        document.lines[i].description.trim().isNotEmpty
                    ? () => onSaveLineAsItem(document.lines[i])
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: enabled ? onAddLine : null,
                icon: const Icon(Icons.add),
                label: const Text('Add line'),
              ),
            ),
          ],
        ),
        gap,
        SectionCard(
          title: 'Notes and terms',
          children: [
            TextFormField(
              initialValue: document.notes,
              maxLines: 3,
              enabled: enabled,
              decoration: InputDecoration(
                labelText: document.type == DocumentType.creditNote
                    ? 'Reason for the credit'
                    : 'Notes for the customer',
                alignLabelWithHint: true,
              ),
              onChanged: (value) => onChanged(document.copyWith(notes: value)),
            ),
            gap,
            TextFormField(
              initialValue: document.terms,
              maxLines: 3,
              enabled: enabled,
              decoration: const InputDecoration(
                labelText: 'Terms and conditions',
                alignLabelWithHint: true,
              ),
              onChanged: (value) => onChanged(document.copyWith(terms: value)),
            ),
          ],
        ),
        if (summary != null) ...[gap, summary!],
        const SizedBox(height: 32),
      ],
    );
  }
}
