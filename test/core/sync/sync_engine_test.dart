import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/core/sync/sync_engine.dart';
import 'package:invoice_generator/features/business/domain/business.dart';

import '../data/local_store_test.dart' show customer;
import 'fake_remote_store.dart';

/// One simulated device: its own database and engine, a shared server.
class Device {
  Device._(this.db, this.stores, this.engine);

  final AppDatabase db;
  final Stores stores;
  final SyncEngine engine;

  static Future<Device> open(
    FakeRemoteStore remote, {
    required DateTime Function() clock,
    int pageSize = 500,
  }) async {
    final db = await AppDatabase.inMemory();
    final stores = Stores(db, clock: clock);
    final engine = SyncEngine(
      db: db,
      stores: stores,
      remote: remote,
      businessId: 'b1',
      // Long enough that tests control every sync themselves.
      debounce: const Duration(hours: 1),
      pageSize: pageSize,
    );
    return Device._(db, stores, engine);
  }

  Future<void> close() async {
    await engine.dispose();
    await db.close();
  }
}

void main() {
  late FakeRemoteStore remote;
  late Device phone;
  late Device laptop;
  var phoneTime = DateTime(2026, 10, 21, 9);
  var laptopTime = DateTime(2026, 10, 21, 9);

  setUp(() async {
    remote = FakeRemoteStore();
    phoneTime = DateTime(2026, 10, 21, 9);
    laptopTime = DateTime(2026, 10, 21, 9);
    phone = await Device.open(remote, clock: () => phoneTime);
    laptop = await Device.open(remote, clock: () => laptopTime);
  });

  tearDown(() async {
    await phone.close();
    await laptop.close();
  });

  test('a record made on one device reaches the other', () async {
    await phone.stores.customers.save(customer('c1', 'Acme'));

    await phone.engine.syncNow();
    await laptop.engine.syncNow();

    expect((await laptop.stores.customers.byId('c1'))!.name, 'Acme');
    expect(phone.engine.status.value.phase, SyncPhase.synced);
    expect(phone.engine.status.value.pending, 0);
  });

  test('records live under the business in Firestore', () async {
    await phone.stores.customers.save(customer('c1', 'Acme'));
    await phone.engine.syncNow();

    expect(remote.collections.keys, contains('businesses/b1/customers'));
  });

  test('the later edit wins a conflict, on both devices', () async {
    await phone.stores.customers.save(customer('c1', 'Acme'));
    await phone.engine.syncNow();
    await laptop.engine.syncNow();

    phoneTime = phoneTime.add(const Duration(minutes: 1));
    await phone.stores.customers.save(customer('c1', 'Acme (phone)'));
    laptopTime = laptopTime.add(const Duration(minutes: 2));
    await laptop.stores.customers.save(customer('c1', 'Acme (laptop)'));

    await phone.engine.syncNow();
    await laptop.engine.syncNow();
    await phone.engine.syncNow();

    expect((await phone.stores.customers.byId('c1'))!.name, 'Acme (laptop)');
    expect((await laptop.stores.customers.byId('c1'))!.name, 'Acme (laptop)');
  });

  test('a deletion reaches the other device', () async {
    await phone.stores.customers.save(customer('c1', 'Acme'));
    await phone.engine.syncNow();
    await laptop.engine.syncNow();

    phoneTime = phoneTime.add(const Duration(minutes: 1));
    await phone.stores.customers.delete('c1');
    await phone.engine.syncNow();
    await laptop.engine.syncNow();

    expect(await laptop.stores.customers.byId('c1'), isNull);
  });

  test('offline keeps changes pending and pushes them once back', () async {
    remote.offline = true;
    await phone.stores.customers.save(customer('c1', 'Acme'));

    await phone.engine.syncNow();
    expect(phone.engine.status.value.phase, SyncPhase.offline);
    expect(phone.engine.status.value.pending, 1);

    remote.offline = false;
    await phone.engine.syncNow();
    expect(phone.engine.status.value.phase, SyncPhase.synced);
    expect(phone.engine.status.value.pending, 0);
  });

  test('pulls page by page and only fetches what is new', () async {
    final small = await Device.open(
      remote,
      clock: () => laptopTime,
      pageSize: 2,
    );
    addTearDown(small.close);
    for (var i = 0; i < 5; i++) {
      await phone.stores.customers.save(customer('c$i', 'Customer $i'));
    }
    await phone.engine.syncNow();

    await small.engine.syncNow();
    expect(await small.stores.customers.count(), 5);

    final writesBefore = remote.writes;
    await small.engine.syncNow();
    expect(remote.writes, writesBefore, reason: 'nothing to push');
    expect(await small.stores.customers.count(), 5);
  });

  test('the business document syncs at businesses/{id}', () async {
    await phone.stores.businesses.save(
      Business(
        id: 'b1',
        ownerUid: 'u1',
        legalName: 'Acme Traders',
        stateCode: '29',
        createdAt: DateTime(2026),
      ),
    );
    await phone.engine.syncNow();
    await laptop.engine.syncNow();

    expect(remote.collections['businesses']!.keys, ['b1']);
    expect(
      (await laptop.stores.businesses.byId('b1'))!.legalName,
      'Acme Traders',
    );
  });

  test('live updates arrive without another sync', () async {
    await laptop.engine.syncNow();
    await laptop.engine.startLive();

    await phone.stores.customers.save(customer('c1', 'Acme'));
    await phone.engine.syncNow();
    await pumpEventQueue();

    expect((await laptop.stores.customers.byId('c1'))!.name, 'Acme');
  });
}
