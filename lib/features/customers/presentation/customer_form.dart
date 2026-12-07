import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/fields.dart';
import '../../../core/data/address.dart';
import '../../../core/gst/gstin.dart';
import '../data/customer_repository.dart';
import '../domain/customer.dart';

/// Creates or edits a customer. Pops with the saved [Customer].
Future<Customer?> showCustomerForm(BuildContext context, {Customer? customer}) {
  return showResponsiveDialog<Customer>(
    context,
    builder: (_) => CustomerForm(customer: customer),
  );
}

class CustomerForm extends StatefulWidget {
  const CustomerForm({super.key, this.customer});

  final Customer? customer;

  @override
  State<CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<CustomerForm> {
  final _formKey = GlobalKey<FormState>();
  final _repository = sessionGet<CustomerRepository>();
  late final Customer? _original = widget.customer;

  late final _name = TextEditingController(text: _original?.name);
  late final _gstin = TextEditingController(text: _original?.gstin);
  late final _phone = TextEditingController(text: _original?.phone);
  late final _email = TextEditingController(text: _original?.email);
  late final _line1 = TextEditingController(
    text: _original?.billingAddress.line1,
  );
  late final _line2 = TextEditingController(
    text: _original?.billingAddress.line2,
  );
  late final _city = TextEditingController(
    text: _original?.billingAddress.city,
  );
  late final _pincode = TextEditingController(
    text: _original?.billingAddress.pincode,
  );
  late final _shipLine1 = TextEditingController(
    text: _original?.shippingAddress?.line1,
  );
  late final _shipCity = TextEditingController(
    text: _original?.shippingAddress?.city,
  );
  late final _shipPincode = TextEditingController(
    text: _original?.shippingAddress?.pincode,
  );
  late final _notes = TextEditingController(text: _original?.notes);
  late String? _stateCode = _original?.billingAddress.stateCode;
  late String? _shipStateCode = _original?.shippingAddress?.stateCode;
  late bool _separateShipping = _original?.shippingAddress != null;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _gstin,
      _phone,
      _email,
      _line1,
      _line2,
      _city,
      _pincode,
      _shipLine1,
      _shipCity,
      _shipPincode,
      _notes,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  void _onGstinChanged(String value) {
    final gstin = Gstin.normalize(value);
    if (gstin.length >= 2 && Gstin.isValid(gstin)) {
      setState(() => _stateCode = Gstin.stateCodeOf(gstin));
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final gstin = _text(_gstin) == null ? null : Gstin.normalize(_gstin.text);
    final customer = Customer(
      id: _original?.id ?? _repository.newId(),
      name: _name.text.trim(),
      gstin: gstin,
      billingAddress: Address(
        line1: _text(_line1),
        line2: _text(_line2),
        city: _text(_city),
        pincode: _text(_pincode),
        stateCode: _stateCode,
      ),
      shippingAddress: _separateShipping
          ? Address(
              line1: _text(_shipLine1),
              city: _text(_shipCity),
              pincode: _text(_shipPincode),
              stateCode: _shipStateCode,
            )
          : null,
      email: _text(_email),
      phone: _text(_phone),
      notes: _text(_notes),
      createdAt: _original?.createdAt ?? DateTime.now(),
    );
    await _repository.save(customer);
    if (mounted) Navigator.pop(context, customer);
  }

  @override
  Widget build(BuildContext context) {
    final gap = const SizedBox(height: 16);
    return Scaffold(
      appBar: AppBar(
        title: Text(_original == null ? 'New customer' : 'Edit customer'),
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
            TextFormField(
              controller: _name,
              autofocus: _original == null,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (value) =>
                  value == null || value.trim().isEmpty ? 'Enter a name' : null,
            ),
            gap,
            TextFormField(
              controller: _gstin,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'GSTIN (for registered businesses)',
              ),
              onChanged: _onGstinChanged,
              validator: (value) => value == null || value.trim().isEmpty
                  ? null
                  : Gstin.validate(value),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (value) {
                      final email = value?.trim() ?? '';
                      return email.isEmpty || email.contains('@')
                          ? null
                          : 'Not an email address';
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Billing address',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            gap,
            TextFormField(
              controller: _line1,
              decoration: const InputDecoration(labelText: 'Address line 1'),
            ),
            gap,
            TextFormField(
              controller: _line2,
              decoration: const InputDecoration(labelText: 'Address line 2'),
            ),
            gap,
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _city,
                    decoration: const InputDecoration(labelText: 'City'),
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 140,
                  child: TextFormField(
                    controller: _pincode,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'PIN code'),
                    validator: (value) {
                      final pin = value?.trim() ?? '';
                      return pin.isEmpty || RegExp(r'^\d{6}$').hasMatch(pin)
                          ? null
                          : '6 digits';
                    },
                  ),
                ),
              ],
            ),
            gap,
            StateDropdownField(
              label: 'State',
              stateCode: _stateCode,
              helperText: 'The place of supply for GST',
              onChanged: (value) => setState(() => _stateCode = value),
              validator: (value) {
                final gstin = Gstin.normalize(_gstin.text);
                if (gstin.isNotEmpty &&
                    value != null &&
                    gstin.length >= 2 &&
                    gstin.substring(0, 2) != value) {
                  return 'Does not match the GSTIN';
                }
                return null;
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ship to a different address'),
              value: _separateShipping,
              onChanged: (value) => setState(() => _separateShipping = value),
            ),
            if (_separateShipping) ...[
              TextFormField(
                controller: _shipLine1,
                decoration: const InputDecoration(
                  labelText: 'Shipping address',
                ),
              ),
              gap,
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _shipCity,
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 140,
                    child: TextFormField(
                      controller: _shipPincode,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'PIN code'),
                    ),
                  ),
                ],
              ),
              gap,
              StateDropdownField(
                label: 'Shipping state',
                stateCode: _shipStateCode,
                onChanged: (value) => setState(() => _shipStateCode = value),
              ),
            ],
            const SizedBox(height: 24),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notes (only for you)',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
