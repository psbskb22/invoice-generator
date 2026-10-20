import 'dart:async';

import 'package:invoice_generator/core/data/local_store.dart';
import 'package:invoice_generator/core/sync/remote_store.dart';

/// In-memory server shared by the simulated devices in sync tests.
class FakeRemoteStore implements RemoteStore {
  final Map<String, Map<String, ({SyncRecord record, DateTime syncedAt})>>
  collections = {};
  final _changes = StreamController<String>.broadcast();

  /// While true, every call fails like an unreachable server.
  bool offline = false;
  int writes = 0;

  var _serverMillis = 1000000;
  DateTime _now() => DateTime.fromMillisecondsSinceEpoch(_serverMillis += 10);

  void _check() {
    if (offline) throw const RemoteUnavailable('offline');
  }

  List<RemoteRecord> _since(String collection, DateTime? since) {
    final entries = (collections[collection]?.values.toList() ?? [])
      ..sort((a, b) => a.syncedAt.compareTo(b.syncedAt));
    return [
      for (final entry in entries)
        if (since == null || !entry.syncedAt.isBefore(since))
          RemoteRecord(entry.record, syncedAt: entry.syncedAt),
    ];
  }

  @override
  Future<List<RemoteRecord>> changedSince(
    String collection, {
    DateTime? since,
    int limit = 500,
  }) async {
    _check();
    return _since(collection, since).take(limit).toList();
  }

  @override
  Stream<List<RemoteRecord>> watchSince(String collection, {DateTime? since}) {
    return _changes.stream
        .where((changed) => changed == collection)
        .map((_) => _since(collection, since));
  }

  @override
  Future<RemoteRecord?> get(String collection, String id) async {
    _check();
    final entry = collections[collection]?[id];
    return entry == null
        ? null
        : RemoteRecord(entry.record, syncedAt: entry.syncedAt);
  }

  @override
  Future<List<RemoteRecord>> where(
    String collection,
    String field,
    Object value, {
    int limit = 10,
  }) async {
    _check();
    return [
      for (final entry
          in collections[collection]?.values ??
              const <({SyncRecord record, DateTime syncedAt})>[])
        if (entry.record.json[field] == value)
          RemoteRecord(entry.record, syncedAt: entry.syncedAt),
    ].take(limit).toList();
  }

  @override
  Future<void> put(String collection, SyncRecord record) async {
    _check();
    writes++;
    (collections[collection] ??= {})[record.id] = (
      record: record,
      syncedAt: _now(),
    );
    _changes.add(collection);
  }
}
