import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/data/local_store.dart';
import 'package:invoice_generator/core/data/stores.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/core/network/network_info.dart';
import 'package:invoice_generator/core/session/session_controller.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_controller.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';
import 'package:invoice_generator/features/business/domain/business.dart';

import '../../features/auth/presentation/controller/auth_controller_test.dart'
    show MockAuthRepository, buildController;
import '../sync/fake_remote_store.dart';

class FakeNetwork implements NetworkInfo {
  bool online = true;

  @override
  Future<bool> get isConnected async => online;

  @override
  Stream<bool> get onStatusChange => const Stream.empty();
}

void main() {
  final user = UserEntity(
    id: 'u1',
    email: 'priya@acme.in',
    createdAt: DateTime(2026),
  );
  final business = Business(
    id: 'b1',
    ownerUid: 'u1',
    legalName: 'Acme Traders',
    stateCode: '29',
    createdAt: DateTime(2026),
  );

  late FakeRemoteStore remote;
  late FakeNetwork network;
  late AuthController auth;
  late SessionController session;
  late List<AppDatabase> opened;

  setUp(() {
    remote = FakeRemoteStore();
    network = FakeNetwork();
    auth = buildController(MockAuthRepository());
    opened = [];
    session = SessionController(
      auth: auth,
      remote: remote,
      network: network,
      openDatabase: (_) async {
        final db = await AppDatabase.inMemory();
        opened.add(db);
        return db;
      },
    );
  });

  tearDown(() => session.dispose());

  /// Signs in and waits until the session settles.
  Future<SessionState> signIn() async {
    final settled = Completer<SessionState>();
    void listener() {
      final state = session.state.value;
      if (state is! SessionOpening &&
          state is! SessionClosed &&
          !settled.isCompleted) {
        settled.complete(state);
      }
    }

    session.state.addListener(listener);
    auth.state.value = Authenticated(user);
    final state = await settled.future;
    session.state.removeListener(listener);
    return state;
  }

  test('a new account goes to business setup', () async {
    expect(await signIn(), isA<SessionNeedsBusiness>());
  });

  test('creating the business opens the session and uploads it', () async {
    await signIn();

    await session.createBusiness(business);
    await pumpEventQueue();

    expect(session.state.value, isA<SessionReady>());
    expect(session.business, business);
    expect(session.get<Stores>().businesses, isNotNull);
    await session.syncNow();
    expect(remote.collections['businesses']!.keys, ['b1']);
  });

  test('a new device loads the business from the server', () async {
    await remote.put(
      'businesses',
      SyncRecord(id: 'b1', json: business.toJson(), updatedAt: 1),
    );

    final state = await signIn();

    expect(state, isA<SessionReady>());
    expect((state as SessionReady).business.legalName, 'Acme Traders');
  });

  test('a new device that is offline asks to connect', () async {
    network.online = false;

    expect(await signIn(), isA<SessionNeedsNetwork>());

    network.online = true;
    await remote.put(
      'businesses',
      SyncRecord(id: 'b1', json: business.toJson(), updatedAt: 1),
    );
    await session.retry();
    expect(session.state.value, isA<SessionReady>());
  });

  test('signing out closes the session and its scope', () async {
    await signIn();
    await session.createBusiness(business);

    auth.state.value = const Unauthenticated();
    await pumpEventQueue();

    expect(session.state.value, isA<SessionClosed>());
    expect(() => session.get<Stores>(), throwsStateError);
  });
}
