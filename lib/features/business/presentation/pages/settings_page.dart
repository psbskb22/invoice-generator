import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/shell/sync_status_indicator.dart';
import '../../../../app/widgets/common.dart';
import '../../../../app/widgets/fields.dart';
import '../../../../core/data/address.dart';
import '../../../../core/gst/gstin.dart';
import '../../../../core/payments/upi.dart';
import '../../../../core/session/session_controller.dart';
import '../../../auth/presentation/controller/auth_controller.dart';
import '../../../developer/presentation/developer_section.dart';
import '../../../documents/domain/document_numbering.dart';
import '../../../documents/pdf/pdf_template.dart';
import '../../../documents/pdf/printable_document.dart';
import '../../../documents/pdf/sample_document.dart';
import '../../../documents/presentation/pdf/document_pdf_preview.dart';
import '../../domain/business.dart';

/// Business profile, numbering, invoice defaults and the account.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = JustDi.get<SessionController>();
    return SignalBuilder<SessionState>(
      signal: session.state,
      builder: (context, state, _) {
        if (state is! SessionReady) return const SizedBox.shrink();
        return _BusinessForm(
          // Rebuild the form when the business changes on another device.
          key: ValueKey(state.business),
          business: state.business,
          email: state.user.email,
        );
      },
    );
  }
}

class _BusinessForm extends StatefulWidget {
  const _BusinessForm({super.key, required this.business, required this.email});

  final Business business;
  final String email;

  @override
  State<_BusinessForm> createState() => _BusinessFormState();
}

class _BusinessFormState extends State<_BusinessForm> {
  final _formKey = GlobalKey<FormState>();
  late Business _b = widget.business;
  late final _fields = {
    'legalName': TextEditingController(text: _b.legalName),
    'tradeName': TextEditingController(text: _b.tradeName),
    'gstin': TextEditingController(text: _b.gstin),
    'pan': TextEditingController(text: _b.pan),
    'phone': TextEditingController(text: _b.phone),
    'email': TextEditingController(text: _b.email),
    'website': TextEditingController(text: _b.website),
    'line1': TextEditingController(text: _b.address.line1),
    'line2': TextEditingController(text: _b.address.line2),
    'city': TextEditingController(text: _b.address.city),
    'pincode': TextEditingController(text: _b.address.pincode),
    'accountName': TextEditingController(text: _b.bank.accountName),
    'accountNumber': TextEditingController(text: _b.bank.accountNumber),
    'ifsc': TextEditingController(text: _b.bank.ifsc),
    'bankName': TextEditingController(text: _b.bank.bankName),
    'branch': TextEditingController(text: _b.bank.branch),
    'upiId': TextEditingController(text: _b.upiId),
    'dueDays': TextEditingController(text: '${_b.defaultDueDays}'),
    'notes': TextEditingController(text: _b.defaultNotes),
    'terms': TextEditingController(text: _b.defaultTerms),
    'invoicePrefix': TextEditingController(text: _b.numbering.invoicePrefix),
    'quotePrefix': TextEditingController(text: _b.numbering.quotePrefix),
    'creditNotePrefix': TextEditingController(
      text: _b.numbering.creditNotePrefix,
    ),
    'receiptPrefix': TextEditingController(text: _b.numbering.receiptPrefix),
  };
  late GstRegistration _registration = _b.registration;
  late String _stateCode = _b.stateCode;
  late int _digits = _b.numbering.digits;
  late PdfTemplate _template = PdfTemplate.byId(_b.templateId);

  /// `null` until a colour is picked: the template's own colour.
  late int? _accent = _b.accentColor;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _text(String key) {
    final value = _fields[key]!.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    _b = _fromForm();
    await JustDi.get<SessionController>().updateBusiness(_b);
    if (!mounted) return;
    setState(() => _saving = false);
    showMessage(context, 'Business details saved');
  }

  /// The business as the form has it now. Required fields left empty keep
  /// their saved value; [_save] validates first.
  Business _fromForm() {
    final gstin = _text('gstin') == null
        ? null
        : Gstin.normalize(_text('gstin')!);
    return Business(
      id: _b.id,
      ownerUid: _b.ownerUid,
      createdAt: _b.createdAt,
      legalName: _text('legalName') ?? _b.legalName,
      tradeName: _text('tradeName'),
      gstin: _registration == GstRegistration.unregistered ? null : gstin,
      registration: _registration,
      stateCode: _stateCode,
      pan: _text('pan')?.toUpperCase(),
      address: Address(
        line1: _text('line1'),
        line2: _text('line2'),
        city: _text('city'),
        pincode: _text('pincode'),
        stateCode: _stateCode,
      ),
      phone: _text('phone'),
      email: _text('email'),
      website: _text('website'),
      logoPath: _b.logoPath,
      signaturePath: _b.signaturePath,
      bank: BankDetails(
        accountName: _text('accountName'),
        accountNumber: _text('accountNumber'),
        ifsc: _text('ifsc')?.toUpperCase(),
        bankName: _text('bankName'),
        branch: _text('branch'),
      ),
      upiId: _text('upiId'),
      defaultDueDays: int.tryParse(_fields['dueDays']!.text.trim()) ?? 15,
      defaultNotes: _text('notes'),
      defaultTerms: _text('terms'),
      templateId: _template.name,
      accentColor: _accent,
      numbering: NumberingSettings(
        invoicePrefix: _text('invoicePrefix') ?? _b.numbering.invoicePrefix,
        quotePrefix: _text('quotePrefix') ?? _b.numbering.quotePrefix,
        creditNotePrefix:
            _text('creditNotePrefix') ?? _b.numbering.creditNotePrefix,
        receiptPrefix: _text('receiptPrefix') ?? _b.numbering.receiptPrefix,
        digits: _digits,
      ),
    );
  }

  /// A sample invoice in the chosen template and colour, with the details
  /// as typed so far.
  void _previewDesign() {
    final business = _fromForm();
    final printable = PrintableDocument.of(
      sampleInvoice(business),
      business,
      template: _template,
    );
    showResponsiveDialog<void>(
      context,
      builder: (context) => Scaffold(
        appBar: AppBar(
          leading: const CloseButton(),
          title: Text('${_template.label} template'),
        ),
        body: DocumentPdfPreview(printable: printable),
      ),
    );
  }

  Widget _field(
    String key,
    String label, {
    String? helper,
    TextInputType? keyboard,
    TextCapitalization caps = TextCapitalization.none,
    FormFieldValidator<String>? validator,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: _fields[key],
      keyboardType: keyboard,
      textCapitalization: caps,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        alignLabelWithHint: maxLines > 1,
      ),
      validator: validator,
    );
  }

  Widget _row(List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) => constraints.maxWidth < 520
        ? Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(height: 16),
                children[i],
              ],
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: children[i]),
              ],
            ],
          ),
  );

  String? _prefixValidator(String? value) =>
      DocumentNumbering.validatePrefix(value?.trim() ?? '', _digits);

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    final chargesGst = _registration != GstRegistration.unregistered;
    final sample = DocumentNumbering.format(
      _fields['invoicePrefix']!.text.trim().isEmpty
          ? 'INV'
          : _fields['invoicePrefix']!.text.trim(),
      '2026-27',
      1,
      _digits,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _saving ? null : _save,
              child: const Text('Save'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SectionCard(
                  title: 'Business',
                  children: [
                    _row([
                      _field(
                        'legalName',
                        'Legal name',
                        caps: TextCapitalization.words,
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      _field(
                        'tradeName',
                        'Trade name (optional)',
                        caps: TextCapitalization.words,
                      ),
                    ]),
                    gap,
                    _row([
                      DropdownButtonFormField<GstRegistration>(
                        initialValue: _registration,
                        decoration: const InputDecoration(
                          labelText: 'GST registration',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: GstRegistration.regular,
                            child: Text('Registered (regular)'),
                          ),
                          DropdownMenuItem(
                            value: GstRegistration.composition,
                            child: Text('Composition scheme'),
                          ),
                          DropdownMenuItem(
                            value: GstRegistration.unregistered,
                            child: Text('Not registered'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _registration = value!),
                      ),
                      if (chargesGst)
                        _field(
                          'gstin',
                          'GSTIN',
                          caps: TextCapitalization.characters,
                          validator: (v) => Gstin.validate(v ?? ''),
                        )
                      else
                        const SizedBox.shrink(),
                    ]),
                    gap,
                    _row([
                      StateDropdownField(
                        label: 'State',
                        stateCode: _stateCode,
                        onChanged: (value) =>
                            setState(() => _stateCode = value ?? _stateCode),
                        validator: (value) {
                          final gstin = Gstin.normalize(_fields['gstin']!.text);
                          if (chargesGst &&
                              gstin.length >= 2 &&
                              gstin.substring(0, 2) != value) {
                            return 'Does not match the GSTIN';
                          }
                          return null;
                        },
                      ),
                      _field(
                        'pan',
                        'PAN',
                        caps: TextCapitalization.characters,
                        validator: (v) {
                          final pan = v?.trim().toUpperCase() ?? '';
                          return pan.isEmpty ||
                                  RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$')
                                      .hasMatch(pan)
                              ? null
                              : 'Not a valid PAN';
                        },
                      ),
                    ]),
                  ],
                ),
                gap,
                SectionCard(
                  title: 'Address and contact',
                  children: [
                    _field('line1', 'Address line 1'),
                    gap,
                    _field('line2', 'Address line 2'),
                    gap,
                    _row([
                      _field('city', 'City'),
                      _field(
                        'pincode',
                        'PIN code',
                        keyboard: TextInputType.number,
                        validator: (v) {
                          final pin = v?.trim() ?? '';
                          return pin.isEmpty || RegExp(r'^\d{6}$').hasMatch(pin)
                              ? null
                              : '6 digits';
                        },
                      ),
                    ]),
                    gap,
                    _row([
                      _field('phone', 'Phone', keyboard: TextInputType.phone),
                      _field(
                        'email',
                        'Email',
                        keyboard: TextInputType.emailAddress,
                      ),
                    ]),
                    gap,
                    _field('website', 'Website', keyboard: TextInputType.url),
                  ],
                ),
                gap,
                SectionCard(
                  title: 'Getting paid',
                  children: [
                    _field(
                      'upiId',
                      'UPI ID',
                      helper:
                          'Shown as a QR code on invoices, e.g. acme@okicici',
                      validator: (v) {
                        final upi = v?.trim() ?? '';
                        return upi.isEmpty || Upi.isValidId(upi)
                            ? null
                            : 'Looks like name@bank';
                      },
                    ),
                    gap,
                    _row([
                      _field('accountName', 'Account holder'),
                      _field(
                        'accountNumber',
                        'Account number',
                        keyboard: TextInputType.number,
                      ),
                    ]),
                    gap,
                    _row([
                      _field(
                        'ifsc',
                        'IFSC',
                        caps: TextCapitalization.characters,
                        validator: (v) {
                          final ifsc = v?.trim().toUpperCase() ?? '';
                          return ifsc.isEmpty ||
                                  RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$')
                                      .hasMatch(ifsc)
                              ? null
                              : 'Not a valid IFSC';
                        },
                      ),
                      _field('bankName', 'Bank'),
                      _field('branch', 'Branch'),
                    ]),
                  ],
                ),
                gap,
                SectionCard(
                  title: 'Invoice defaults',
                  children: [
                    SizedBox(
                      width: 220,
                      child: _field(
                        'dueDays',
                        'Payment due after (days)',
                        keyboard: TextInputType.number,
                        validator: (v) {
                          final days = int.tryParse(v?.trim() ?? '');
                          return days == null || days < 0 || days > 365
                              ? '0–365'
                              : null;
                        },
                      ),
                    ),
                    gap,
                    _field('notes', 'Default notes', maxLines: 2),
                    gap,
                    _field(
                      'terms',
                      'Default terms and conditions',
                      maxLines: 3,
                    ),
                  ],
                ),
                gap,
                _DesignSection(
                  template: _template,
                  accent: _accent ?? _template.defaultAccent,
                  onTemplate: (template) =>
                      setState(() => _template = template),
                  onAccent: (accent) => setState(() => _accent = accent),
                  onPreview: _previewDesign,
                ),
                gap,
                SectionCard(
                  title: 'Numbering',
                  children: [
                    Text(
                      'Next invoice looks like $sample. Numbers restart each financial year.',
                    ),
                    gap,
                    _row([
                      _field(
                        'invoicePrefix',
                        'Invoices',
                        validator: _prefixValidator,
                      ),
                      _field(
                        'quotePrefix',
                        'Quotes',
                        validator: _prefixValidator,
                      ),
                      _field(
                        'creditNotePrefix',
                        'Credit notes',
                        validator: _prefixValidator,
                      ),
                      _field(
                        'receiptPrefix',
                        'Receipts',
                        validator: _prefixValidator,
                      ),
                    ]),
                    gap,
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<int>(
                        initialValue: _digits,
                        decoration: const InputDecoration(labelText: 'Digits'),
                        items: const [
                          DropdownMenuItem(value: 3, child: Text('3 (001)')),
                          DropdownMenuItem(value: 4, child: Text('4 (0001)')),
                          DropdownMenuItem(value: 5, child: Text('5 (00001)')),
                        ],
                        onChanged: (value) => setState(() => _digits = value!),
                      ),
                    ),
                  ],
                ),
                gap,
                SectionCard(
                  title: 'Account',
                  children: [
                    Text('Signed in as ${widget.email}'),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: SyncStatusIndicator(),
                    ),
                    gap,
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: JustDi.get<AuthController>().signOut,
                        icon: const Icon(Icons.logout),
                        label: const Text('Sign out'),
                      ),
                    ),
                  ],
                ),
                // Compiled out of release and profile builds.
                if (kDebugMode) ...[gap, const DeveloperSection()],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Template and accent colour for PDFs.
class _DesignSection extends StatelessWidget {
  const _DesignSection({
    required this.template,
    required this.accent,
    required this.onTemplate,
    required this.onAccent,
    required this.onPreview,
  });

  final PdfTemplate template;
  final int accent;
  final ValueChanged<PdfTemplate> onTemplate;
  final ValueChanged<int> onAccent;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Invoice design',
      children: [
        Text('Template', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in PdfTemplate.values)
              ChoiceChip(
                label: Text(option.label),
                selected: option == template,
                onSelected: (_) => onTemplate(option),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(template.description, style: theme.textTheme.bodySmall),
        const SizedBox(height: 16),
        Text('Colour', style: theme.textTheme.labelLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: color, value: name)
                in PdfTemplate.accents.entries)
              _Swatch(
                color: Color(color),
                name: name,
                selected: color == accent,
                onTap: () => onAccent(color),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onPreview,
            icon: const Icon(Icons.preview_outlined),
            label: const Text('Preview'),
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.onSurface;
    return Tooltip(
      message: name,
      child: Semantics(
        button: true,
        selected: selected,
        label: name,
        child: InkResponse(
          onTap: onTap,
          radius: 22,
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? outline : Colors.transparent,
                width: 2,
              ),
            ),
            child: selected
                ? const Icon(Icons.check, color: Colors.white, size: 20)
                : null,
          ),
        ),
      ),
    );
  }
}
