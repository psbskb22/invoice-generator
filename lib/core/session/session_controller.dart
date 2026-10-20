import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';

import '../../features/auth/domain/entities/user_entity.dart';
import '../../features/auth/presentation/controller/auth_controller.dart';
import '../../features/auth/presentation/controller/auth_state.dart';
import '../../features/business/domain/business.dart';
import '../../features/customers/data/customer_repository.dart';
import '../../features/documents/data/document_repository.dart';
import '../../features/items/data/item_repository.dart';
import '../../features/payments/data/payment_repository.dart';
import '../../features/recurring/data/recurring_repository.dart';
import '../data/stores.dart';
import '../database/app_database.dart';
import '../database/sql.dart';
import '../network/network_info.dart';
import '../sync/remote_store.dart';
import '../sync/sync_engine.dart';

sealed class SessionState {
  const SessionState();
}

/// Signed out.
final class SessionClosed extends SessionState {
  const SessionClosed();
}

/// Opening the user's database and finding their business.
final class SessionOpening extends SessionState {
  const SessionOpening();
}

/// Signed in, but no business exists yet: show the setup screen.
final class SessionNeedsBusiness extends SessionState {
  const SessionNeedsBusiness(this.user);
  final UserEntity user;
}

/// A new device must be online once to load the user's business.
final class SessionNeedsNetwork extends SessionState {
  const SessionNeedsNetwork(this.user);
  final UserEntity user;
}

final class SessionReady extends SessionState {
  const SessionReady(this.user, this.business);
  final UserEntity user;
  final Business business;
}

final class SessionFailed extends SessionState {
  const SessionFailed(this.message);
  final String message;
}

/// Everything tied to the signed-in user: their local database, their
/// business, and the sync engine.
///
/// Follows [AuthController.state]: opens on sign-in, closes on sign-out.
/// Session services are registered in a just_di scope, closed with the
/// session.
class SessionController {
  SessionController({
    required this._auth,
    required this._remote,
    required this._network,
    Future<AppDatabase> Function(String uid)? openDatabase,
    this.syncInterval = const Duration(minutes: 5),
  }) : _openDatabase = openDatabase ?? AppDatabase.open {
    _auth.state.addListener(_onAuthChanged);
    _onAuthChanged();
  }

  final AuthController _auth;
  final RemoteStore _remote;
  final NetworkInfo _network;
  final Future<AppDatabase> Function(String uid) _openDatabase;
  final Duration syncInterval;

  final Signal<SessionState> state = Signal(
    const SessionClosed(),
    debugLabel: 'session',
  );

  /// Mirrors the current session's sync status, for status indicators.
  final Signal<SyncStatus> syncStatus = Signal(SyncStatus.idle);

  UserEntity? _user;
  AppDatabase? _db;
  Stores? _stores;
  SyncEngine? _sync;
  DiScope? _scope;
  Timer? _periodicSync;

  /// Making due recurring invoices, awaited before the database closes.
  Future<void>? _recurringRun;
  Future<void>? _opening;

  /// Session services: [Stores], [AppDatabase], [SyncEngine] and the
  /// repositories. Only while [state] is [SessionReady].
  T get<T extends Object>() {
    final scope = _scope;
    if (scope == null) throw StateError('No open session.');
    return scope.get<T>();
  }

  Business? get business => switch (state.value) {
    SessionReady(:final business) => business,
    _ => null,
  };

  void _onAuthChanged() {
    switch (_auth.state.value) {
      case Authenticated(:final user) when user.id != _user?.id:
        _opening = open(user);
      case Unauthenticated() when _user != null:
        unawaited(close());
      default:
        break;
    }
  }

  Future<void> open(UserEntity user) async {
    await _opening;
    await close();
    _user = user;
    state.value = const SessionOpening();
    try {
      _db = await _openDatabase(user.id);
      _stores = Stores(_db!);
      await _resolveBusiness();
    } catch (e, stack) {
      debugPrint('SessionController: open failed ($e)\n$stack');
      state.value = SessionFailed('$e');
    }
  }

  /// Tries again after [SessionNeedsNetwork] or [SessionFailed].
  Future<void> retry() async {
    final user = _user;
    if (user == null) return;
    if (_stores == null) return open(user);
    state.value = const SessionOpening();
    await _resolveBusiness();
  }

  /// Creates the user's business and starts the session.
  Future<void> createBusiness(Business business) async {
    await _stores!.businesses.save(business);
    _start(business);
  }

  /// Saves changes to the business profile; [state] follows.
  Future<void> updateBusiness(Business business) =>
      _stores!.businesses.save(business);

  Future<void> syncNow() async => _sync?.syncNow();

  Future<void> _resolveBusiness() async {
    final user = _user!;
    final stores = _stores!;
    final local = await stores.businesses.find(
      where: 'owner_uid = ${Sql.value(user.id)}',
      limit: 1,
    );
    var business = local.isEmpty ? null : local.single;

    if (business == null) {
      // A new device: the business may already exist on the server.
      try {
        if (!await _network.isConnected) {
          state.value = SessionNeedsNetwork(user);
          return;
        }
        final found = await _remote.where(
          SyncEngine.businessCollection,
          'ownerUid',
          user.id,
          limit: 1,
        );
        if (found.isNotEmpty) {
          await stores.businesses.applyRemote(found.first.record);
          business = await stores.businesses.byId(found.first.record.id);
        }
      } on RemoteUnavailable {
        state.value = SessionNeedsNetwork(user);
        return;
      }
    }

    if (business == null) {
      state.value = SessionNeedsBusiness(user);
    } else {
      _start(business);
    }
  }

  void _start(Business business) {
    final user = _user!;
    final db = _db!;
    final stores = _stores!;
    final sync = _sync = SyncEngine(
      db: db,
      stores: stores,
      remote: _remote,
      businessId: business.id,
      network: _network,
    );
    sync.status.addListener(_forwardSyncStatus);
    stores.businesses.revision.addListener(_reloadBusiness);
    final documents = DocumentRepository(stores.documents);
    final recurring = RecurringRepository(stores.recurring, documents);
    _scope = JustDi.createScope(debugLabel: 'session ${user.id}')
      ..registerSingleton<AppDatabase>(db)
      ..registerSingleton<Stores>(stores)
      ..registerSingleton<SyncEngine>(sync)
      ..registerSingleton(CustomerRepository(stores.customers))
      ..registerSingleton(ItemRepository(stores.items))
      ..registerSingleton(documents)
      ..registerSingleton(
        PaymentRepository(stores.payments, credits: documents),
      )
      ..registerSingleton(recurring);
    state.value = SessionReady(user, business);

    // Recurring invoices wait for the first sync, so a schedule another
    // device already ran is not run again here.
    unawaited(
      sync.syncNow().then((_) {
        _makeRecurring(recurring);
        return sync.startLive();
      }),
    );
    _periodicSync = Timer.periodic(syncInterval, (_) async {
      await sync.syncNow();
      _makeRecurring(recurring);
    });
  }

  /// Makes the recurring invoices that are due, one run at a time.
  void _makeRecurring(RecurringRepository recurring) {
    if (_recurringRun != null || _scope == null) return;
    final business = this.business;
    if (business == null) return;
    _recurringRun = recurring
        .catchUp(business)
        .then<void>((_) {})
        .catchError((Object error) {
          debugPrint('Recurring invoices failed: $error');
        })
        .whenComplete(() => _recurringRun = null);
  }

  void _forwardSyncStatus() {
    final sync = _sync;
    if (sync != null) syncStatus.value = sync.status.value;
  }

  Future<void> _reloadBusiness() async {
    final current = state.value;
    if (current is! SessionReady) return;
    final latest = await _stores?.businesses.byId(current.business.id);
    if (latest != null && latest != current.business) {
      state.value = SessionReady(current.user, latest);
    }
  }

  Future<void> close() async {
    _periodicSync?.cancel();
    _periodicSync = null;
    final sync = _sync;
    _sync = null;
    sync?.status.removeListener(_forwardSyncStatus);
    // Let a sync in progress finish before its database closes.
    await sync?.dispose();
    await _recurringRun;
    _stores?.businesses.revision.removeListener(_reloadBusiness);
    _scope?.close(dispose: false);
    _scope = null;
    final db = _db;
    _db = null;
    _stores = null;
    _user = null;
    await db?.close();
    syncStatus.value = SyncStatus.idle;
    if (state.value is! SessionClosed) state.value = const SessionClosed();
  }

  Future<void> dispose() async {
    _auth.state.removeListener(_onAuthChanged);
    await close();
  }
}
