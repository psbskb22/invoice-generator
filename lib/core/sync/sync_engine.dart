import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_signals/just_signals.dart';

import '../data/local_store.dart';
import '../data/stores.dart';
import '../database/app_database.dart';
import '../database/sql.dart';
import '../network/network_info.dart';
import 'remote_store.dart';

enum SyncPhase { idle, syncing, synced, offline, failed }

@immutable
class SyncStatus {
  const SyncStatus(
    this.phase, {
    this.lastSyncedAt,
    this.pending = 0,
    this.message,
  });

  static const idle = SyncStatus(SyncPhase.idle);

  final SyncPhase phase;
  final DateTime? lastSyncedAt;

  /// Local changes waiting to be pushed.
  final int pending;
  final String? message;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.phase == phase &&
      other.lastSyncedAt == lastSyncedAt &&
      other.pending == pending &&
      other.message == message;

  @override
  int get hashCode => Object.hash(phase, lastSyncedAt, pending, message);
}

/// Keeps the local database and Firestore in step for one business.
///
/// - **Push:** local changes (`dirty` rows) are written to Firestore, stamped
///   with server time.
/// - **Pull:** records stored since the last cursor are fetched page by page;
///   live listeners keep pulling while online.
/// - **Conflicts:** the change with the newer `updatedAt` wins.
class SyncEngine {
  SyncEngine({
    required this._db,
    required this._stores,
    required this._remote,
    required this.businessId,
    this._network,
    this.debounce = const Duration(seconds: 2),
    this.pageSize = 500,
  }) {
    for (final store in [_stores.businesses, ..._stores.businessScoped]) {
      store.localEdits.addListener(_scheduleSoon);
    }
  }

  final AppDatabase _db;
  final Stores _stores;
  final RemoteStore _remote;
  final NetworkInfo? _network;
  final String businessId;
  final Duration debounce;
  final int pageSize;

  final Signal<SyncStatus> status = Signal(SyncStatus.idle, debugLabel: 'sync');

  static const businessCollection = 'businesses';

  String collectionOf(LocalStore<Object> store) =>
      '$businessCollection/$businessId/${store.table}';

  Future<void>? _run;
  bool _runAgain = false;
  bool _disposed = false;
  Timer? _debounceTimer;
  final List<StreamSubscription<List<RemoteRecord>>> _live = [];

  /// Work started by timers and listeners, awaited by [dispose].
  final Set<Future<void>> _inFlight = {};

  /// Pushes local changes, then pulls the server's. Safe to call often:
  /// overlapping calls fold into one extra round.
  Future<void> syncNow() {
    if (_disposed) return Future.value();
    final running = _run;
    if (running != null) {
      _runAgain = true;
      return running;
    }
    return _run = _sync().whenComplete(() => _run = null);
  }

  Future<void> _sync() async {
    try {
      do {
        _runAgain = false;
        if (_network != null && !await _network.isConnected) {
          await _setStatus(SyncPhase.offline);
          return;
        }
        await _setStatus(SyncPhase.syncing);
        await _pushAll();
        await _pullAll();
        if (_disposed) return;
        status.value = SyncStatus(
          SyncPhase.synced,
          lastSyncedAt: DateTime.now(),
          pending: await _pendingCount(),
        );
      } while (_runAgain && !_disposed);
    } on RemoteUnavailable catch (e) {
      await _setStatus(SyncPhase.offline, message: e.message);
    } catch (e, stack) {
      if (_disposed) return; // the session closed mid-sync
      debugPrint('SyncEngine: sync failed ($e)\n$stack');
      await _setStatus(SyncPhase.failed, message: '$e');
    }
  }

  /// Listens for server changes while the app runs. Call after a first
  /// [syncNow] so the cursors are current.
  Future<void> startLive() => _track(() async {
    for (final store in _stores.businessScoped) {
      if (_disposed) return;
      final since = await _cursor(store.table);
      if (_disposed) return;
      _live.add(
        _remote
            .watchSince(collectionOf(store), since: since)
            .listen(
              (records) => _track(() => _applyPulled(store, records)),
              onError: (Object e) => debugPrint('SyncEngine: live error ($e)'),
            ),
      );
    }
  });

  /// Stops syncing. Completes once a sync in progress has finished, so the
  /// database can be closed safely afterwards.
  Future<void> dispose() async {
    _disposed = true;
    _debounceTimer?.cancel();
    for (final subscription in _live) {
      subscription.cancel();
    }
    _live.clear();
    for (final store in [_stores.businesses, ..._stores.businessScoped]) {
      store.localEdits.removeListener(_scheduleSoon);
    }
    await _run;
    await Future.wait(_inFlight.toList());
  }

  /// Runs [work] unless disposed, so [dispose] can wait for it. Failures
  /// after disposal are expected (the database is closing) and dropped.
  Future<void> _track(Future<void> Function() work) {
    if (_disposed) return Future.value();
    late final Future<void> future;
    future = work()
        .catchError((Object e) {
          if (!_disposed) debugPrint('SyncEngine: background work failed ($e)');
        })
        .whenComplete(() => _inFlight.remove(future));
    _inFlight.add(future);
    return future;
  }

  // ── Push ─────────────────────────────────────────────────────────────────

  Future<void> _pushAll() async {
    await _push(_stores.businesses, businessCollection);
    for (final store in _stores.businessScoped) {
      await _push(store, collectionOf(store));
    }
  }

  Future<void> _push(LocalStore<Object> store, String collection) async {
    while (true) {
      final batch = await store.pending();
      if (batch.isEmpty) return;
      for (final record in batch) {
        await _remote.put(collection, record);
        await store.markPushed(record);
      }
      if (batch.length < 200) return;
    }
  }

  // ── Pull ─────────────────────────────────────────────────────────────────

  Future<void> _pullAll() async {
    final business = await _remote.get(businessCollection, businessId);
    if (business != null &&
        await _stores.businesses.applyRemote(business.record)) {
      _stores.businesses.notifyChanged();
    }
    for (final store in _stores.businessScoped) {
      await _pull(store);
    }
  }

  Future<void> _pull(LocalStore<Object> store) async {
    var since = await _cursor(store.table);
    while (true) {
      final page = await _remote.changedSince(
        collectionOf(store),
        since: since,
        limit: pageSize,
      );
      final newest = await _applyPulled(store, page);
      // Pages overlap by the boundary timestamp (>= since); stop once a page
      // brings nothing newer or is the last one.
      if (page.length < pageSize || newest == null || newest == since) return;
      since = newest;
    }
  }

  /// Applies pulled records and advances the cursor. Returns the newest
  /// server time seen.
  Future<DateTime?> _applyPulled(
    LocalStore<Object> store,
    List<RemoteRecord> records,
  ) async {
    DateTime? newest;
    var changed = false;
    for (final remote in records) {
      if (await store.applyRemote(remote.record)) changed = true;
      final syncedAt = remote.syncedAt;
      if (syncedAt != null && (newest == null || syncedAt.isAfter(newest))) {
        newest = syncedAt;
      }
    }
    if (changed) store.notifyChanged();
    if (newest != null) await _saveCursor(store.table, newest);
    return newest;
  }

  Future<DateTime?> _cursor(String table) async {
    final rows = await _db.query(
      'SELECT pulled_until FROM sync_cursors '
      'WHERE collection = ${Sql.value(table)}',
    );
    return rows.isEmpty
        ? null
        : DateTime.fromMillisecondsSinceEpoch(
            (rows.single['pulled_until'] as num).toInt(),
          );
  }

  Future<void> _saveCursor(String table, DateTime value) async {
    final current = await _cursor(table);
    if (current != null && !value.isAfter(current)) return;
    final millis = value.millisecondsSinceEpoch;
    final updated = await _db.execute(
      'UPDATE sync_cursors SET pulled_until = $millis '
      'WHERE collection = ${Sql.value(table)}',
    );
    if (updated.affectedRows == 0) {
      await _db.execute(
        'INSERT INTO sync_cursors (collection, pulled_until) '
        'VALUES (${Sql.value(table)}, $millis)',
      );
    }
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  void _scheduleSoon() {
    if (_disposed) return;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, syncNow);
  }

  Future<int> _pendingCount() async {
    var total = await _stores.businesses.pendingCount();
    for (final store in _stores.businessScoped) {
      total += await store.pendingCount();
    }
    return total;
  }

  Future<void> _setStatus(SyncPhase phase, {String? message}) async {
    if (_disposed) return;
    status.value = SyncStatus(
      phase,
      lastSyncedAt: status.value.lastSyncedAt,
      pending: await _pendingCount(),
      message: message,
    );
  }
}
