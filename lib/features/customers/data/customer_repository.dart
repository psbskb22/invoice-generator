import 'package:just_signals/just_signals.dart';
import 'package:uuid/uuid.dart';

import '../../../core/data/local_store.dart';
import '../domain/customer.dart';

class CustomerRepository {
  CustomerRepository(this._customers, {String Function()? newId})
    : _newId = newId ?? const Uuid().v4;

  final LocalStore<Customer> _customers;
  final String Function() _newId;

  Signal<int> get revision => _customers.revision;

  String newId() => _newId();

  Future<Customer?> byId(String id) => _customers.byId(id);

  /// Alphabetical; [search] matches name, GSTIN, phone or email.
  Future<List<Customer>> list({String search = ''}) async {
    final customers = await _customers.find(orderBy: 'name');
    final query = search.trim().toLowerCase();
    if (query.isEmpty) return customers;
    return [
      for (final customer in customers)
        if ([
          customer.name,
          customer.gstin,
          customer.phone,
          customer.email,
        ].any((field) => field?.toLowerCase().contains(query) ?? false))
          customer,
    ];
  }

  Future<void> save(Customer customer) => _customers.save(customer);

  /// Documents keep their own copy of the customer, so they are unaffected.
  Future<void> delete(String id) => _customers.delete(id);
}
