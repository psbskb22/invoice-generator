import '../../features/business/domain/business.dart';
import '../../features/customers/domain/customer.dart';
import '../../features/documents/domain/document.dart';
import '../../features/items/domain/item.dart';
import '../../features/payments/domain/payment.dart';
import '../../features/recurring/domain/recurring_profile.dart';
import '../database/app_database.dart';
import 'json.dart';
import 'local_store.dart';

int? _dayColumn(Object? value) =>
    value is String ? Json.parseDay(value).millisecondsSinceEpoch : null;

final businessSpec = StoreSpec<Business>(
  table: 'businesses',
  fromJson: Business.fromJson,
  toJson: (business) => business.toJson(),
  columns: {'owner_uid': (json) => json['ownerUid']},
);

final customerSpec = StoreSpec<Customer>(
  table: 'customers',
  fromJson: Customer.fromJson,
  toJson: (customer) => customer.toJson(),
  columns: {
    'name': (json) => json['name'],
    'gstin': (json) => json['gstin'],
    'phone': (json) => json['phone'],
    'email': (json) => json['email'],
  },
);

final itemSpec = StoreSpec<Item>(
  table: 'items',
  fromJson: Item.fromJson,
  toJson: (item) => item.toJson(),
  columns: {
    'name': (json) => json['name'],
    'hsn_sac': (json) => json['hsnSac'],
  },
);

final documentSpec = StoreSpec<Document>(
  table: 'documents',
  fromJson: Document.fromJson,
  toJson: (document) => document.toJson(),
  columns: {
    'type': (json) => json['type'],
    'number': (json) => json['number'],
    'status': (json) => json['status'],
    'customer_id': (json) => json['customerId'],
    'issue_date': (json) => _dayColumn(json['issueDate']),
    'due_date': (json) => _dayColumn(json['dueDate']),
    'total': (json) => json['totalPaise'] ?? 0,
    'related_id': (json) => json['relatedId'],
  },
);

final paymentSpec = StoreSpec<Payment>(
  table: 'payments',
  fromJson: Payment.fromJson,
  toJson: (payment) => payment.toJson(),
  columns: {
    'document_id': (json) => json['documentId'],
    'customer_id': (json) => json['customerId'],
    'date': (json) => _dayColumn(json['date']),
    'amount': (json) => json['amountPaise'],
  },
);

final recurringSpec = StoreSpec<RecurringProfile>(
  table: 'recurring',
  fromJson: RecurringProfile.fromJson,
  toJson: (profile) => profile.toJson(),
  columns: {
    'customer_id': (json) =>
        (json['template'] as Map<String, dynamic>?)?['customerId'],
    'next_run': (json) => _dayColumn(json['nextRun']),
    'active': (json) => json['active'] ?? true,
  },
);

/// Every store of one signed-in session.
class Stores {
  Stores(AppDatabase db, {DateTime Function()? clock})
    : businesses = LocalStore(db, businessSpec, clock: clock),
      customers = LocalStore(db, customerSpec, clock: clock),
      items = LocalStore(db, itemSpec, clock: clock),
      documents = LocalStore(db, documentSpec, clock: clock),
      payments = LocalStore(db, paymentSpec, clock: clock),
      recurring = LocalStore(db, recurringSpec, clock: clock);

  final LocalStore<Business> businesses;
  final LocalStore<Customer> customers;
  final LocalStore<Item> items;
  final LocalStore<Document> documents;
  final LocalStore<Payment> payments;
  final LocalStore<RecurringProfile> recurring;

  /// The stores kept under `businesses/{id}/<table>` in Firestore.
  List<LocalStore<Object>> get businessScoped => [
    customers,
    items,
    documents,
    payments,
    recurring,
  ];
}
