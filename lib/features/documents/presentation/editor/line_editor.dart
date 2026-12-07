import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/widgets/fields.dart';
import '../../../../core/format/money.dart';
import '../../../../core/gst/gst_calculator.dart';
import '../../../items/domain/item.dart';
import '../../domain/document.dart';

/// Edits one document line. Picking a catalog item fills its description,
/// HSN/SAC, unit, rate and GST rate.
class LineEditor extends StatefulWidget {
  const LineEditor({
    super.key,
    required this.index,
    required this.line,
    required this.amounts,
    required this.items,
    required this.pricesIncludeTax,
    required this.onChanged,
    required this.onRemove,
    this.onSaveAsItem,
  });

  final int index;
  final DocumentLine line;
  final LineAmounts amounts;
  final List<Item> items;

  /// Whether the document's rates include GST; item rates are converted to
  /// match.
  final bool pricesIncludeTax;
  final ValueChanged<DocumentLine> onChanged;
  final VoidCallback onRemove;

  /// Saves the typed line to the catalog, when offered.
  final VoidCallback? onSaveAsItem;

  @override
  State<LineEditor> createState() => _LineEditorState();
}

class _LineEditorState extends State<LineEditor> {
  late final _description = TextEditingController(
    text: widget.line.description,
  );
  late final _hsnSac = TextEditingController(text: widget.line.hsnSac);
  late final _quantity = TextEditingController(
    text: _formatQuantity(widget.line.quantity),
  );
  final _descriptionFocus = FocusNode();

  static String _formatQuantity(double quantity) =>
      quantity == quantity.roundToDouble()
      ? quantity.toStringAsFixed(0)
      : '$quantity';

  DocumentLine get _line => widget.line;

  @override
  void didUpdateWidget(LineEditor old) {
    super.didUpdateWidget(old);
    // Picking an item changes these from outside the text fields.
    if (_line.description != _description.text) {
      _description.text = _line.description;
    }
    if ((_line.hsnSac ?? '') != _hsnSac.text) _hsnSac.text = _line.hsnSac ?? '';
  }

  @override
  void dispose() {
    _description.dispose();
    _hsnSac.dispose();
    _quantity.dispose();
    _descriptionFocus.dispose();
    super.dispose();
  }

  DocumentLine _copy({
    String? itemId,
    String? description,
    String? hsnSac,
    double? quantity,
    String? unit,
    int? ratePaise,
    int? discountBp,
    int? gstRateBp,
  }) => DocumentLine(
    id: _line.id,
    itemId: itemId ?? _line.itemId,
    description: description ?? _line.description,
    hsnSac: hsnSac ?? _line.hsnSac,
    quantity: quantity ?? _line.quantity,
    unit: unit ?? _line.unit,
    ratePaise: ratePaise ?? _line.ratePaise,
    discountBp: discountBp ?? _line.discountBp,
    gstRateBp: gstRateBp ?? _line.gstRateBp,
  );

  void _pickItem(Item item) {
    var rate = item.ratePaise;
    if (item.priceIncludesTax != widget.pricesIncludeTax &&
        item.gstRateBp > 0) {
      rate = item.priceIncludesTax
          ? (rate * 10000 / (10000 + item.gstRateBp)).round()
          : (rate * (10000 + item.gstRateBp) / 10000).round();
    }
    widget.onChanged(
      _copy(
        itemId: item.id,
        description: item.name,
        hsnSac: item.hsnSac ?? '',
        unit: item.unit,
        ratePaise: rate,
        gstRateBp: item.gstRateBp,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final description = RawAutocomplete<Item>(
      textEditingController: _description,
      focusNode: _descriptionFocus,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        if (query.isEmpty) return widget.items.take(8);
        return widget.items
            .where((item) => item.name.toLowerCase().contains(query))
            .take(8);
      },
      displayStringForOption: (item) => item.name,
      onSelected: _pickItem,
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
          TextFormField(
            controller: controller,
            focusNode: focusNode,
            decoration: InputDecoration(
              labelText: 'Item or description',
              isDense: true,
              suffixIcon: widget.onSaveAsItem == null
                  ? null
                  : IconButton(
                      tooltip: 'Save to items',
                      icon: const Icon(Icons.bookmark_add_outlined),
                      onPressed: widget.onSaveAsItem,
                    ),
            ),
            onChanged: (value) => widget.onChanged(_copy(description: value)),
          ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260, maxWidth: 420),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final item in options)
                  ListTile(
                    dense: true,
                    title: Text(item.name),
                    subtitle: Text(
                      '${Money.format(item.ratePaise)}/${item.unit}'
                      '${item.hsnSac == null ? '' : ' · ${item.kind.codeLabel} ${item.hsnSac}'}',
                    ),
                    onTap: () => onSelected(item),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    // Each field with its share of a row's width.
    final fields = <(int, Widget)>[
      (
        4,
        TextFormField(
          controller: _hsnSac,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'HSN/SAC',
            isDense: true,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          onChanged: (value) => widget.onChanged(_copy(hsnSac: value)),
        ),
      ),
      (
        3,
        TextFormField(
          controller: _quantity,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          textAlign: TextAlign.end,
          decoration: const InputDecoration(
            labelText: 'Qty',
            isDense: true,
            floatingLabelBehavior: FloatingLabelBehavior.always,
          ),
          validator: (value) {
            final quantity = double.tryParse(value ?? '');
            return quantity == null || quantity <= 0 ? '> 0' : null;
          },
          onChanged: (value) {
            final quantity = double.tryParse(value);
            if (quantity != null) {
              widget.onChanged(_copy(quantity: quantity));
            }
          },
        ),
      ),
      (
        4,
        UnitDropdownField(
          unit: _line.unit,
          dense: true,
          onChanged: (unit) => widget.onChanged(_copy(unit: unit)),
        ),
      ),
      (
        5,
        MoneyFormField(
          label: widget.pricesIncludeTax ? 'Rate incl. GST' : 'Rate',
          paise: _line.ratePaise,
          dense: true,
          onChanged: (paise) => widget.onChanged(_copy(ratePaise: paise ?? 0)),
        ),
      ),
      (
        3,
        PercentFormField(
          label: 'Disc.',
          basisPoints: _line.discountBp,
          dense: true,
          onChanged: (bp) => widget.onChanged(_copy(discountBp: bp)),
        ),
      ),
      (
        4,
        GstRateDropdownField(
          basisPoints: _line.gstRateBp,
          dense: true,
          onChanged: (bp) => widget.onChanged(_copy(gstRateBp: bp)),
        ),
      ),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${widget.index}.',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                Expanded(child: description),
                IconButton(
                  tooltip: 'Remove line',
                  icon: const Icon(Icons.close),
                  onPressed: widget.onRemove,
                ),
              ],
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                // Indented under the description when there is room; all six
                // fields in a row when wide, two rows of three otherwise.
                final indent = constraints.maxWidth >= 480 ? 28.0 : 0.0;
                final perRow = constraints.maxWidth - indent >= 680 ? 6 : 3;
                return Padding(
                  padding: EdgeInsets.only(left: indent, right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      for (var i = 0; i < fields.length; i += perRow)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 12,
                          children: [
                            for (final (flex, field)
                                in fields.skip(i).take(perRow))
                              Expanded(flex: flex, child: field),
                          ],
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            'Amount',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            Money.format(widget.amounts.total),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
