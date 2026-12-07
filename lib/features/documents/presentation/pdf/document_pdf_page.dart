import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/session_access.dart';
import '../../../../app/widgets/common.dart';
import '../../../../app/widgets/live_query.dart';
import '../../../../core/layout/window_size.dart';
import '../../../payments/data/payment_repository.dart';
import '../../../payments/domain/invoice_balance.dart';
import '../../data/document_repository.dart';
import '../../domain/document.dart';
import '../../pdf/pdf_template.dart';
import '../../pdf/printable_document.dart';
import '../document_routes.dart';
import 'document_pdf_preview.dart';
import 'pdf_actions.dart';

/// A document as its customer will see it, with print, share or save, and
/// a choice of template.
class DocumentPdfPage extends StatefulWidget {
  const DocumentPdfPage({super.key, required this.type, required this.id});

  final DocumentType type;
  final String id;

  @override
  State<DocumentPdfPage> createState() => _DocumentPdfPageState();
}

class _DocumentPdfPageState extends State<DocumentPdfPage> {
  final _repository = sessionGet<DocumentRepository>();
  final _payments = sessionGet<PaymentRepository>();
  late final _query = LiveQuery(
    _load,
    triggers: [_repository.revision, _payments.revision],
  );

  /// The document, what is paid and credited on it, and for a credit note
  /// the invoice it is against.
  Future<(Document?, InvoiceBalance?, Document?)> _load() async {
    final document = await _repository.byId(widget.id);
    if (document == null) return (null, null, null);
    final relatedId = document.relatedId;
    return (
      document,
      await _payments.balanceOf(document),
      relatedId == null ? null : await _repository.byId(relatedId),
    );
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _close() => context.go('${widget.type.path}/${widget.id}');

  Future<void> _useTemplate(Document document, PdfTemplate template) =>
      _repository.save(
        document.copyWith(templateId: template.name),
        currentBusiness(),
      );

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<(Document?, InvoiceBalance?, Document?)?>(
      signal: _query.data,
      builder: (context, loaded, _) {
        final document = loaded?.$1;
        if (document == null) {
          return Scaffold(
            appBar: AppBar(leading: BackButton(onPressed: _close)),
            body: loaded == null
                ? const Center(child: CircularProgressIndicator())
                : EmptyState(
                    icon: Icons.search_off,
                    title:
                        'This ${widget.type.label.toLowerCase()} no longer exists.',
                  ),
          );
        }

        final printable = PrintableDocument.of(
          document,
          currentBusiness(),
          paidPaise: loaded!.$2?.paidPaise ?? 0,
          creditedPaise: loaded.$2?.creditedPaise ?? 0,
          related: document.type == DocumentType.creditNote ? loaded.$3 : null,
        );
        final compact = WindowSize.of(context).isCompact;
        void print() => PdfActions.print(context, printable);
        void export() => PdfActions.export(context, printable);

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyP, control: true):
                print,
            const SingleActivator(LogicalKeyboardKey.keyP, meta: true): print,
            const SingleActivator(LogicalKeyboardKey.escape): _close,
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              appBar: AppBar(
                leading: BackButton(onPressed: _close),
                title: Text(printable.jobName),
                actions: [
                  TemplateMenu(
                    current: printable.template,
                    onSelected: (template) => _useTemplate(document, template),
                  ),
                  IconButton(
                    tooltip: 'Print (Ctrl+P)',
                    icon: const Icon(Icons.print_outlined),
                    onPressed: print,
                  ),
                  if (compact)
                    IconButton(
                      tooltip: PdfActions.exportLabel,
                      icon: Icon(PdfActions.exportIcon),
                      onPressed: export,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: FilledButton.icon(
                        onPressed: export,
                        icon: Icon(PdfActions.exportIcon),
                        label: Text(PdfActions.exportLabel),
                      ),
                    ),
                  const SizedBox(width: 12),
                ],
              ),
              body: DocumentPdfPreview(printable: printable),
            ),
          ),
        );
      },
    );
  }
}

/// Picks the PDF template.
class TemplateMenu extends StatelessWidget {
  const TemplateMenu({
    super.key,
    required this.current,
    required this.onSelected,
  });

  final PdfTemplate current;
  final ValueChanged<PdfTemplate> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<PdfTemplate>(
      tooltip: 'Template: ${current.label}',
      icon: const Icon(Icons.style_outlined),
      initialValue: current,
      onSelected: onSelected,
      itemBuilder: (context) => [
        for (final template in PdfTemplate.values)
          CheckedPopupMenuItem(
            value: template,
            checked: template == current,
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(template.label),
              subtitle: Text(template.description),
            ),
          ),
      ],
    );
  }
}
