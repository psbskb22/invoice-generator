import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:invoice_generator/app/router.dart';
import 'package:invoice_generator/app/theme.dart';
import 'package:invoice_generator/core/data/address.dart';
import 'package:invoice_generator/core/database/app_database.dart';
import 'package:invoice_generator/core/services/file_export_service.dart';
import 'package:invoice_generator/core/session/session_controller.dart';
import 'package:invoice_generator/features/auth/domain/entities/user_entity.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_controller.dart';
import 'package:invoice_generator/features/auth/presentation/controller/auth_state.dart';
import 'package:invoice_generator/features/business/domain/business.dart';
import 'package:just_di/just_di.dart';
import 'package:material_ui/material_ui.dart';

import '../core/session/session_controller_test.dart' show FakeNetwork;
import '../core/sync/fake_remote_store.dart';
import '../features/auth/presentation/controller/auth_controller_test.dart'
    show MockAuthRepository, buildController;

final testUser = UserEntity(
  id: 'u1',
  email: 'priya@acmetraders.in',
  displayName: 'Priya Sharma',
  createdAt: DateTime(2026),
);

final testBusiness = Business(
  id: 'b1',
  ownerUid: 'u1',
  legalName: 'Acme Traders Pvt Ltd',
  stateCode: '29',
  createdAt: DateTime(2026),
  address: const Address(city: 'Bengaluru', stateCode: '29'),
);

/// The real app (router, shell, screens) over an in-memory session with a
/// fake server, signed in and with a business. Database work runs for real,
/// so drive it with [settle] rather than plain pumps.
class AppHarness {
  AppHarness._(this.tester, this.auth, this.session, this.router, this.network);

  final WidgetTester tester;
  final AuthController auth;
  final SessionController session;
  final GoRouter router;

  /// Online at the start, so the session can open; set
  /// [FakeNetwork.online] to false to stop syncing.
  final FakeNetwork network;

  static Future<AppHarness> start(
    WidgetTester tester, {
    Size size = const Size(1440, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // A test that failed before closing leaves its services behind.
    JustDi.reset();
    final auth = buildController(MockAuthRepository());
    late SessionController session;
    final network = FakeNetwork();
    await tester.runAsync(() async {
      JustDi.registerSingleton(auth);
      JustDi.registerSingleton(FileExportService());
      session = SessionController(
        auth: auth,
        remote: FakeRemoteStore(),
        network: network,
        openDatabase: (_) => AppDatabase.inMemory(),
      );
      JustDi.registerSingleton(session);
      auth.state.value = Authenticated(testUser);
      while (session.state.value is! SessionNeedsBusiness) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      await session.createBusiness(testBusiness);
    });

    final router = createRouter(auth, session);
    await tester.pumpWidget(
      MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    );
    final harness = AppHarness._(tester, auth, session, router, network);
    await harness.settle();
    return harness;
  }

  /// Lets database work finish and the UI catch up.
  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> go(String location) async {
    router.go(location);
    await settle();
  }

  T get<T extends Object>() => session.get<T>();

  /// Call at the end of each test, before its timers are checked.
  ///
  /// Closing waits for the database's last statement, which the screens may
  /// have run under the test's fake clock: a callback queued there only runs
  /// when the test pumps. So pump and run real async work in turns until
  /// the session has closed, instead of closing inside [WidgetTester.runAsync].
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    var closed = false;
    final closing = session.close().whenComplete(() => closed = true);
    for (var i = 0; !closed; i++) {
      if (i == 100) fail('The session did not close.');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await closing;
    JustDi.reset();
  }
}
