import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/dates.dart';
import '../../core/format/money.dart';
import '../../core/gst/gst_rates.dart';
import '../../core/gst/indian_state.dart';

/// A rupee amount, edited as text and reported in paise.
class MoneyFormField extends StatefulWidget {
  const MoneyFormField({
    super.key,
    required this.label,
    required this.paise,
    required this.onChanged,
    this.required = false,
    this.enabled = true,
    this.dense = false,
  });

  final String label;
  final int? paise;
  final ValueChanged<int?> onChanged;
  final bool required;
  final bool enabled;
  final bool dense;

  @override
  State<MoneyFormField> createState() => _MoneyFormFieldState();
}

class _MoneyFormFieldState extends State<MoneyFormField> {
  late final _controller = TextEditingController(
    text: widget.paise == null ? '' : Money.editable(widget.paise!),
  );

  @override
  void didUpdateWidget(MoneyFormField old) {
    super.didUpdateWidget(old);
    // Follow outside changes (e.g. picking an item) without fighting typing.
    if (widget.paise != Money.parse(_controller.text)) {
      _controller.text = widget.paise == null
          ? ''
          : Money.editable(widget.paise!);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: _controller,
      enabled: widget.enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,₹ ]')),
      ],
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixText: '₹ ',
        isDense: widget.dense,
        floatingLabelBehavior: _labelBehavior(widget.dense),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return widget.required ? 'Required' : null;
        return Money.parse(text) == null ? 'Not an amount' : null;
      },
      onChanged: (value) => widget.onChanged(Money.parse(value)),
    );
  }
}

/// A percentage, edited as text and reported in basis points (10% = 1000).
class PercentFormField extends StatelessWidget {
  const PercentFormField({
    super.key,
    required this.label,
    required this.basisPoints,
    required this.onChanged,
    this.dense = false,
    this.enabled = true,
  });

  final String label;
  final int basisPoints;
  final ValueChanged<int> onChanged;
  final bool dense;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      initialValue: basisPoints == 0
          ? ''
          : GstRates.label(basisPoints).replaceAll('%', ''),
      enabled: enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
      textAlign: TextAlign.end,
      decoration: InputDecoration(
        labelText: label,
        suffixText: '%',
        isDense: dense,
        floatingLabelBehavior: _labelBehavior(dense),
      ),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) return null;
        final parsed = double.tryParse(text);
        if (parsed == null || parsed < 0 || parsed > 100) return '0–100';
        return null;
      },
      onChanged: (value) {
        final parsed = double.tryParse(value.trim());
        if (value.trim().isEmpty) {
          onChanged(0);
        } else if (parsed != null && parsed >= 0 && parsed <= 100) {
          onChanged((parsed * 100).round());
        }
      },
    );
  }
}

/// A calendar date, picked from a dialog.
class DateFormField extends StatelessWidget {
  const DateFormField({
    super.key,
    required this.label,
    required this.date,
    required this.onChanged,
    this.firstDate,
    this.clearable = false,
    this.enabled = true,
  });

  final String label;
  final DateTime? date;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? firstDate;
  final bool clearable;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: date ?? DateTime.now(),
      firstDate: firstDate ?? DateTime(2017, 7),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      onChanged(DateTime.utc(picked.year, picked.month, picked.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          enabled: enabled,
          suffixIcon: clearable && date != null
              ? IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.clear),
                  onPressed: () => onChanged(null),
                )
              : const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(date == null ? '—' : Dates.medium(date!)),
      ),
    );
  }
}

/// Indian state or union territory, searchable by name or code.
class StateDropdownField extends StatelessWidget {
  const StateDropdownField({
    super.key,
    required this.label,
    required this.stateCode,
    required this.onChanged,
    this.helperText,
    this.validator,
    this.enabled = true,
  });

  final String label;
  final String? stateCode;
  final ValueChanged<String?> onChanged;
  final String? helperText;
  final FormFieldValidator<String>? validator;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey(stateCode),
      initialValue: stateCode,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, helperText: helperText),
      items: [
        for (final state in IndianState.all)
          DropdownMenuItem(value: state.code, child: Text('$state')),
      ],
      onChanged: enabled ? onChanged : null,
      validator: validator,
    );
  }
}

/// A GST rate picked from the slabs in [GstRates].
class GstRateDropdownField extends StatelessWidget {
  const GstRateDropdownField({
    super.key,
    required this.basisPoints,
    required this.onChanged,
    this.label = 'GST',
    this.dense = false,
    this.enabled = true,
  });

  final int basisPoints;
  final ValueChanged<int> onChanged;
  final String label;
  final bool dense;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final rates = {
      ...GstRates.current,
      basisPoints,
      ...GstRates.legacy,
    }.toList()..sort();
    return DropdownButtonFormField<int>(
      key: ValueKey(basisPoints),
      initialValue: basisPoints,
      isExpanded: true,
      isDense: dense,
      decoration: InputDecoration(
        labelText: label,
        isDense: dense,
        floatingLabelBehavior: _labelBehavior(dense),
      ),
      items: [
        for (final rate in rates)
          DropdownMenuItem(
            value: rate,
            child: Text(
              GstRates.legacy.contains(rate)
                  ? '${GstRates.label(rate)} (old)'
                  : GstRates.label(rate),
            ),
          ),
      ],
      onChanged: enabled ? (value) => onChanged(value!) : null,
    );
  }
}

/// A GST unit quantity code.
class UnitDropdownField extends StatelessWidget {
  const UnitDropdownField({
    super.key,
    required this.unit,
    required this.onChanged,
    this.dense = false,
    this.enabled = true,
  });

  final String unit;
  final ValueChanged<String> onChanged;
  final bool dense;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final units = {...Units.common.keys, unit};
    return DropdownButtonFormField<String>(
      key: ValueKey(unit),
      initialValue: unit,
      isExpanded: true,
      isDense: dense,
      decoration: InputDecoration(
        labelText: 'Unit',
        isDense: dense,
        floatingLabelBehavior: _labelBehavior(dense),
      ),
      items: [
        for (final code in units)
          DropdownMenuItem(value: code, child: Text(code)),
      ],
      onChanged: enabled ? (value) => onChanged(value!) : null,
    );
  }
}

/// Dense fields sit in narrow grids: their labels stay above the box, where
/// they fit, instead of truncating inside it.
FloatingLabelBehavior? _labelBehavior(bool dense) =>
    dense ? FloatingLabelBehavior.always : null;
