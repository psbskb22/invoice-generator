import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/fields.dart';
import '../data/item_repository.dart';
import '../domain/item.dart';

/// Creates or edits a catalog item. Pops with the saved [Item].
///
/// [template] prefills a new item, e.g. from an invoice line.
Future<Item?> showItemForm(BuildContext context, {Item? item, Item? template}) {
  return showResponsiveDialog<Item>(
    context,
    builder: (_) => ItemForm(item: item, template: template),
  );
}

class ItemForm extends StatefulWidget {
  const ItemForm({super.key, this.item, this.template});

  /// The item to edit; `null` creates one.
  final Item? item;

  /// Values for a new item.
  final Item? template;

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  final _formKey = GlobalKey<FormState>();
  final _repository = sessionGet<ItemRepository>();
  late final Item? _original = widget.item;
  late final Item? _initial = widget.item ?? widget.template;

  late final _name = TextEditingController(text: _initial?.name);
  late final _description = TextEditingController(text: _initial?.description);
  late final _hsnSac = TextEditingController(text: _initial?.hsnSac);
  late ItemKind _kind = _initial?.kind ?? ItemKind.goods;
  late String _unit = _initial?.unit ?? 'NOS';
  late int? _ratePaise = _initial?.ratePaise;
  late int _gstRateBp = _initial?.gstRateBp ?? 1800;
  late bool _priceIncludesTax = _initial?.priceIncludesTax ?? false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _hsnSac.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final description = _description.text.trim();
    final hsnSac = _hsnSac.text.trim();
    final item = Item(
      id: _original?.id ?? _repository.newId(),
      name: _name.text.trim(),
      description: description.isEmpty ? null : description,
      kind: _kind,
      hsnSac: hsnSac.isEmpty ? null : hsnSac,
      unit: _unit,
      ratePaise: _ratePaise ?? 0,
      gstRateBp: _gstRateBp,
      priceIncludesTax: _priceIncludesTax,
      createdAt: _original?.createdAt ?? DateTime.now(),
    );
    await _repository.save(item);
    if (mounted) Navigator.pop(context, item);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(
        title: Text(_original == null ? 'New item' : 'Edit item'),
        leading: const CloseButton(),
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
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            SegmentedButton<ItemKind>(
              segments: const [
                ButtonSegment(
                  value: ItemKind.goods,
                  label: Text('Goods'),
                  icon: Icon(Icons.inventory_2_outlined),
                ),
                ButtonSegment(
                  value: ItemKind.service,
                  label: Text('Service'),
                  icon: Icon(Icons.handyman_outlined),
                ),
              ],
              selected: {_kind},
              onSelectionChanged: (value) =>
                  setState(() => _kind = value.single),
            ),
            gap,
            TextFormField(
              controller: _name,
              autofocus: _original == null,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Enter a name' : null,
            ),
            gap,
            TextFormField(
              controller: _description,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                alignLabelWithHint: true,
              ),
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _hsnSac,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: '${_kind.codeLabel} code',
                      helperText: _kind == ItemKind.goods
                          ? '4 or 6+ digits by turnover'
                          : 'Usually 6 digits, e.g. 998314',
                    ),
                    validator: (value) {
                      final code = value?.trim() ?? '';
                      return code.isEmpty || RegExp(r'^\d{4,8}$').hasMatch(code)
                          ? null
                          : '4 to 8 digits';
                    },
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 140,
                  child: UnitDropdownField(
                    unit: _unit,
                    onChanged: (value) => setState(() => _unit = value),
                  ),
                ),
              ],
            ),
            gap,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: MoneyFormField(
                    label: 'Rate per unit',
                    paise: _ratePaise,
                    onChanged: (value) => _ratePaise = value,
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 140,
                  child: GstRateDropdownField(
                    basisPoints: _gstRateBp,
                    onChanged: (value) => setState(() => _gstRateBp = value),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rate includes GST'),
              subtitle: const Text('GST is backed out of the rate on invoices'),
              value: _priceIncludesTax,
              onChanged: (value) => setState(() => _priceIncludesTax = value),
            ),
          ],
        ),
      ),
    );
  }
}
