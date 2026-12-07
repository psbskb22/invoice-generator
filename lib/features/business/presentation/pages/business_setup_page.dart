import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/gst/gstin.dart';
import '../../../../core/gst/indian_state.dart';
import '../../../../core/session/session_controller.dart';
import '../../../auth/presentation/controller/auth_controller.dart';
import '../../../auth/presentation/widgets/auth_layout.dart';
import '../../domain/business.dart';

/// First-run form that creates the user's business.
class BusinessSetupPage extends StatefulWidget {
  const BusinessSetupPage({super.key});

  @override
  State<BusinessSetupPage> createState() => _BusinessSetupPageState();
}

class _BusinessSetupPageState extends State<BusinessSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _legalName = TextEditingController();
  final _tradeName = TextEditingController();
  final _gstin = TextEditingController();
  final _session = JustDi.get<SessionController>();
  GstRegistration _registration = GstRegistration.regular;
  String? _stateCode;
  bool _saving = false;

  @override
  void dispose() {
    _legalName.dispose();
    _tradeName.dispose();
    _gstin.dispose();
    super.dispose();
  }

  void _onGstinChanged(String value) {
    final gstin = Gstin.normalize(value);
    if (gstin.length >= 2 &&
        IndianState.byCode(gstin.substring(0, 2)) != null) {
      setState(() => _stateCode = gstin.substring(0, 2));
    }
  }

  Future<void> _create() async {
    if (!_formKey.currentState!.validate()) return;
    final state = _session.state.value;
    final user = state is SessionNeedsBusiness ? state.user : null;
    if (user == null) return;

    setState(() => _saving = true);
    final gstin = Gstin.normalize(_gstin.text);
    await _session.createBusiness(
      Business(
        id: const Uuid().v4(),
        ownerUid: user.id,
        legalName: _legalName.text.trim(),
        tradeName: _tradeName.text.trim().isEmpty
            ? null
            : _tradeName.text.trim(),
        gstin: gstin.isEmpty ? null : gstin,
        pan: gstin.isEmpty ? null : Gstin.panOf(gstin),
        registration: _registration,
        stateCode: _stateCode!,
        email: user.email,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final needsGstin = _registration != GstRegistration.unregistered;
    return AuthLayout(
      title: 'Set up your business',
      subtitle:
          'These details appear on your invoices. '
          'You can add your address, logo and bank details later in Settings.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _legalName,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Legal name',
                helperText: 'As registered, e.g. on your GST certificate',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Please enter the business name'
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _tradeName,
              enabled: !_saving,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Trade name (optional)',
                helperText: 'Shown on invoices instead of the legal name',
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<GstRegistration>(
              initialValue: _registration,
              decoration: const InputDecoration(labelText: 'GST registration'),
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
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _registration = value!),
            ),
            if (needsGstin) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _gstin,
                enabled: !_saving,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: 'GSTIN'),
                onChanged: _onGstinChanged,
                validator: (value) =>
                    needsGstin ? Gstin.validate(value ?? '') : null,
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _stateCode,
              key: ValueKey(_stateCode),
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'State',
                helperText: 'Decides whether you charge CGST + SGST or IGST',
              ),
              items: [
                for (final state in IndianState.all)
                  DropdownMenuItem(value: state.code, child: Text('$state')),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _stateCode = value),
              validator: (value) {
                if (value == null) return 'Please choose your state';
                final gstin = Gstin.normalize(_gstin.text);
                if (needsGstin &&
                    gstin.length >= 2 &&
                    gstin.substring(0, 2) != value) {
                  return 'Does not match the state in your GSTIN';
                }
                return null;
              },
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _create,
              style: FilledButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Create business'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _saving ? null : JustDi.get<AuthController>().signOut,
              child: const Text('Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
