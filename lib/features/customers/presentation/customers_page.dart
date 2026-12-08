import 'package:go_router/go_router.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/session_access.dart';
import '../../../app/widgets/common.dart';
import '../../../app/widgets/list_detail_layout.dart';
import '../../../app/widgets/live_query.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/money.dart';
import '../../documents/data/document_repository.dart';
import '../../documents/domain/document.dart';
import '../../documents/presentation/widgets/document_status_chip.dart';
import '../../payments/data/payment_repository.dart';
import '../../payments/domain/invoice_balance.dart';
import '../data/customer_repository.dart';
import '../domain/customer.dart';
import 'customer_form.dart';

/// Customers: the list, and the selected customer beside it on wide screens.
class CustomersPage extends StatelessWidget {
  const CustomersPage({super.key, this.selectedId});

  final String? selectedId;

  @override
  Widget build(BuildContext context) {
    return ListDetailLayout(
      list: _CustomerList(selectedId: selectedId),
      detail: selectedId == null
          ? null
          : _CustomerDetail(key: ValueKey(selectedId), id: selectedId!),
      emptyDetail: const EmptyState(
        icon: Icons.people_outline,
        title: 'Select a customer',
        message: 'Their details and invoices appear here.',
      ),
    );
  }
}

class _CustomerList extends StatefulWidget {
  const _CustomerList({required this.selectedId});

  final String? selectedId;

  @override
  State<_CustomerList> createState() => _CustomerListState();
}

class _CustomerListState extends State<_CustomerList> {
  final _repository = sessionGet<CustomerRepository>();
  final _search = Signal('');
  late final _query = LiveQuery(
    () => _repository.list(search: _search.value),
    triggers: [_repository.revision, _search],
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final customer = await showCustomerForm(context);
    if (customer != null && mounted) context.go('/customers/${customer.id}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Customers'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: _create,
              icon: const Icon(Icons.person_add_alt),
              label: const Text('New'),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SearchField(
              hint: 'Search name, GSTIN, phone or email',
              onChanged: (value) => _search.value = value,
            ),
          ),
          Expanded(
            child: SignalBuilder<List<Customer>?>(
              signal: _query.data,
              builder: (context, customers, _) {
                if (customers == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (customers.isEmpty) {
                  return _search.value.isEmpty
                      ? EmptyState(
                          icon: Icons.people_outline,
                          title: 'No customers yet',
                          message: 'Add the businesses and people you bill.',
                          action: FilledButton.icon(
                            onPressed: _create,
                            icon: const Icon(Icons.person_add_alt),
                            label: const Text('Add a customer'),
                          ),
                        )
                      : const EmptyState(
                          icon: Icons.search_off,
                          title: 'No matching customers',
                        );
                }
                return ListView.builder(
                  padding: ListDetailLayout.listPadding,
                  itemCount: customers.length,
                  itemBuilder: (context, index) {
                    final customer = customers[index];
                    return ListTile(
                      selected: customer.id == widget.selectedId,
                      leading: CircleAvatar(
                        child: Text(
                          customer.name.characters.first.toUpperCase(),
                        ),
                      ),
                      title: Text(
                        customer.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        customer.gstin ??
                            customer.billingAddress.city ??
                            customer.phone ??
                            'Unregistered',
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => context.go('/customers/${customer.id}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerDetail extends StatefulWidget {
  const _CustomerDetail({super.key, required this.id});

  final String id;

  @override
  State<_CustomerDetail> createState() => _CustomerDetailState();
}

class _CustomerDetailState extends State<_CustomerDetail> {
  final _customers = sessionGet<CustomerRepository>();
  final _documents = sessionGet<DocumentRepository>();
  final _payments = sessionGet<PaymentRepository>();
  late final _query = LiveQuery(
    () async => (await _customers.byId(widget.id), await _balances()),
    triggers: [_customers.revision, _documents.revision, _payments.revision],
  );

  /// The customer's invoices and their balances.
  Future<(List<Document>, Map<String, InvoiceBalance>)> _balances() async {
    final invoices = await _documents.list(
      type: DocumentType.invoice,
      customerId: widget.id,
    );
    return (invoices, await _payments.balances(invoices));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _delete(Customer customer) async {
    final ok = await confirm(
      context,
      title: 'Delete ${customer.name}?',
      message: 'Existing invoices keep their copy of the customer details.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok) return;
    await _customers.delete(customer.id);
    if (mounted) context.go('/customers');
  }

  @override
  Widget build(BuildContext context) {
    return SignalBuilder<
      (Customer?, (List<Document>, Map<String, InvoiceBalance>))?
    >(
      signal: _query.data,
      builder: (context, data, _) {
        if (data == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final (customer, (invoices, balances)) = data;
        if (customer == null) {
          return Scaffold(
            appBar: AppBar(
              automaticallyImplyLeading: false,
              leading: _back(context),
            ),
            body: const EmptyState(
              icon: Icons.person_off_outlined,
              title: 'This customer no longer exists',
            ),
          );
        }
        final theme = Theme.of(context);
        final billed = invoices
            .where((d) => d.status != DocumentStatus.voided && !d.isDraft)
            .fold(0, (total, d) => total + d.totalPaise);
        final outstanding = invoices
            .where(InvoiceBalance.tracks)
            .fold(0, (total, d) => total + balances[d.id]!.balancePaise);

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            leading: _back(context),
            title: Text(customer.name),
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => showCustomerForm(context, customer: customer),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(customer),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: PageListView(
            children: [
              if (invoices.isNotEmpty) ...[
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Stat(
                        label: 'Billed so far',
                        value: Money.format(billed),
                      ),
                    ),
                    Expanded(
                      child: Stat(
                        label: 'Outstanding',
                        value: Money.format(outstanding),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              SectionCard(
                title: 'Details',
                children: [
                  if (customer.gstin != null) _Line('GSTIN', customer.gstin!),
                  if (customer.phone != null) _Line('Phone', customer.phone!),
                  if (customer.email != null) _Line('Email', customer.email!),
                  if (!customer.billingAddress.isEmpty ||
                      customer.billingAddress.state != null)
                    _Line(
                      'Billing address',
                      customer.billingAddress.lines.join('\n'),
                    ),
                  if (customer.shippingAddress != null)
                    _Line(
                      'Shipping address',
                      customer.shippingAddress!.lines.join('\n'),
                    ),
                  if (customer.notes != null) _Line('Notes', customer.notes!),
                ],
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Invoices',
                trailing: FilledButton.tonalIcon(
                  onPressed: () =>
                      context.go('/invoices/new?customer=${customer.id}'),
                  icon: const Icon(Icons.add),
                  label: const Text('New invoice'),
                ),
                children: [
                  if (invoices.isEmpty)
                    Text(
                      'No invoices yet.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    )
                  else ...[
                    for (final invoice in invoices)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(invoice.number ?? 'Draft'),
                        subtitle: Text(Dates.medium(invoice.issueDate)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              Money.format(invoice.totalPaise),
                              style: theme.textTheme.bodyMedium,
                            ),
                            const SizedBox(width: 12),
                            DocumentStateChip(
                              invoice,
                              balance: balances[invoice.id],
                            ),
                          ],
                        ),
                        onTap: () => context.go('/invoices/${invoice.id}'),
                      ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget? _back(BuildContext context) => ListDetailLayout.isSplit(context)
      ? null
      : BackButton(onPressed: () => context.go('/customers'));
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }
}
