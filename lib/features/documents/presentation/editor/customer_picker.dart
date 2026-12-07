import 'package:material_ui/material_ui.dart';

import '../../../customers/domain/customer.dart';
import '../../../customers/presentation/customer_form.dart';
import '../../domain/document.dart';

/// Chooses the customer of a document: shows the current one with a change
/// button, or a search box over saved customers with "new customer".
class CustomerPicker extends StatefulWidget {
  const CustomerPicker({
    super.key,
    required this.customers,
    required this.party,
    required this.onSelected,
    this.enabled = true,
  });

  final List<Customer> customers;

  /// The document's current customer details.
  final Party? party;
  final ValueChanged<Customer> onSelected;
  final bool enabled;

  @override
  State<CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<CustomerPicker> {
  late bool _choosing = widget.party == null;

  Future<void> _createNew(String name) async {
    final customer = await showCustomerForm(context);
    if (customer != null) _select(customer);
  }

  void _select(Customer customer) {
    widget.onSelected(customer);
    setState(() => _choosing = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final party = widget.party;

    if (!_choosing && party != null) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(party.name, style: theme.textTheme.titleMedium),
                if (party.gstin != null) Text('GSTIN ${party.gstin}'),
                for (final line in party.address.lines)
                  Text(line, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (widget.enabled)
            TextButton(
              onPressed: () => setState(() => _choosing = true),
              child: const Text('Change'),
            ),
        ],
      );
    }

    return RawAutocomplete<Customer>(
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        return widget.customers.where(
          (customer) =>
              query.isEmpty ||
              customer.name.toLowerCase().contains(query) ||
              (customer.gstin?.toLowerCase().contains(query) ?? false),
        );
      },
      displayStringForOption: (customer) => customer.name,
      onSelected: _select,
      fieldViewBuilder: (context, controller, focusNode, onSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          enabled: widget.enabled,
          autofocus: widget.party == null,
          decoration: InputDecoration(
            labelText: 'Customer',
            hintText: 'Search saved customers',
            prefixIcon: const Icon(Icons.person_search_outlined),
            suffixIcon: TextButton.icon(
              onPressed: () => _createNew(controller.text),
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const Text('New'),
            ),
          ),
          onSubmitted: (_) => onSubmitted(),
        );
      },
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280, maxWidth: 480),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final customer in options)
                  ListTile(
                    title: Text(customer.name),
                    subtitle: Text(
                      customer.gstin ?? customer.billingAddress.city ?? '',
                    ),
                    onTap: () => onSelected(customer),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
