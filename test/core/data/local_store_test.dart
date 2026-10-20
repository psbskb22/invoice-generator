import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/data/local_store.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/features/customers/domain/customer.dart';

Customer customer(String id, String name, {String? gstin}) => Customer(
  id: id,
  name: name,
  gstin: gstin,
  billingAddress: const Address(city: 'Bengaluru', stateCode: '29'),
  createdAt: DateTime(2026, 10, 1),
);

void main() {
  late AppDatabase db;
  late LocalStore<Customer> customers;
  var now = DateTime(2026, 10, 21, 9);

  setUp(() async {
    db = await AppDatabase.inMemory();
    now = DateTime(2026, 10, 21, 9);
    customers = Stores(db, clock: () => now).customers;
  });

  tearDown(() => db.close());

  test('the schema is created at the latest version', () async {
    expect(await db.schemaVersion(), 1);
  });

  test('saves, reads back and finds by column', () async {
    await customers.save(
      customer('c1', "O'Brien Traders", gstin: '29ABCDE1234F1Z5'),
    );
    await customers.save(customer('c2', 'Acme'));

    expect(
      await customers.byId('c1'),
      customer('c1', "O'Brien Traders", gstin: '29ABCDE1234F1Z5'),
    );
    expect(await customers.count(), 2);
    final registered = await customers.find(where: 'gstin IS NOT NULL');
    expect(registered.map((c) => c.name), ["O'Brien Traders"]);
    final sorted = await customers.find(orderBy: 'name');
    expect(sorted.map((c) => c.id), ['c2', 'c1']);
  });

  test('saving again updates the same record', () async {
    await customers.save(customer('c1', 'Acme'));
    await customers.save(customer('c1', 'Acme Pvt Ltd'));

    expect(await customers.count(), 1);
    expect((await customers.byId('c1'))!.name, 'Acme Pvt Ltd');
  });

  test('deleting leaves a tombstone to sync but hides the record', () async {
    await customers.save(customer('c1', 'Acme'));
    await customers.delete('c1');

    expect(await customers.byId('c1'), isNull);
    expect(await customers.count(), 0);
    final pending = await customers.pending();
    expect(pending.single.isDeleted, isTrue);
  });

  test('local edits are pending until pushed', () async {
    await customers.save(customer('c1', 'Acme'));
    final pushed = (await customers.pending()).single;

    await customers.markPushed(pushed);

    expect(await customers.pendingCount(), 0);
  });

  test('an edit made while pushing stays pending', () async {
    await customers.save(customer('c1', 'Acme'));
    final inFlight = (await customers.pending()).single;
    now = now.add(const Duration(seconds: 1));
    await customers.save(customer('c1', 'Acme Pvt Ltd'));

    await customers.markPushed(inFlight);

    expect(await customers.pendingCount(), 1);
  });

  group('applyRemote', () {
    SyncRecord remote(String name, DateTime updatedAt, {int? deletedAt}) =>
        SyncRecord(
          id: 'c1',
          json: customer('c1', name).toJson(),
          updatedAt: updatedAt.millisecondsSinceEpoch,
          deletedAt: deletedAt,
        );

    test('stores a record that is new here', () async {
      expect(await customers.applyRemote(remote('Acme', now)), isTrue);
      expect((await customers.byId('c1'))!.name, 'Acme');
      expect(await customers.pendingCount(), 0);
    });

    test('a newer server change wins', () async {
      await customers.save(customer('c1', 'Mine'));
      final later = now.add(const Duration(minutes: 1));

      expect(await customers.applyRemote(remote('Theirs', later)), isTrue);
      expect((await customers.byId('c1'))!.name, 'Theirs');
    });

    test('an older server change is ignored', () async {
      await customers.save(customer('c1', 'Mine'));
      final earlier = now.subtract(const Duration(minutes: 1));

      expect(await customers.applyRemote(remote('Theirs', earlier)), isFalse);
      expect((await customers.byId('c1'))!.name, 'Mine');
    });

    test('a server tombstone deletes the record', () async {
      await customers.save(customer('c1', 'Acme'));
      final later = now.add(const Duration(minutes: 1));

      await customers.applyRemote(
        remote('Acme', later, deletedAt: later.millisecondsSinceEpoch),
      );

      expect(await customers.byId('c1'), isNull);
    });
  });

  test(
    'revision bumps on every change; localEdits only on local ones',
    () async {
      final before = (customers.revision.value, customers.localEdits.value);
      await customers.save(customer('c1', 'Acme'));
      await customers.applyRemote(
        SyncRecord(
          id: 'c2',
          json: customer('c2', 'Remote').toJson(),
          updatedAt: now.millisecondsSinceEpoch,
        ),
      );
      customers.notifyChanged();

      expect(customers.revision.value, before.$1 + 2);
      expect(customers.localEdits.value, before.$2 + 1);
    },
  );
}
