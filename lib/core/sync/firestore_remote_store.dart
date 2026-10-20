import 'dart:async';

import 'package:just_firebase/just_firebase.dart';

import '../data/local_store.dart';
import 'remote_store.dart';

/// [RemoteStore] over Firestore through just_firebase.
///
/// Documents hold the entity JSON plus `updatedAt`, `deletedAt` and the
/// server-stamped `syncedAt` that pulls page through.
class FirestoreRemoteStore implements RemoteStore {
  FirestoreRemoteStore(
    this._firestore, {
    this.timeout = const Duration(seconds: 20),
  });

  final JustFirestore _firestore;

  /// Firestore writes wait for the server while offline; give up after this
  /// and retry on the next sync (the SDK still delivers the queued write).
  final Duration timeout;

  static const _syncedAt = 'syncedAt';
  static const _updatedAt = 'updatedAt';
  static const _deletedAt = 'deletedAt';

  @override
  Future<List<RemoteRecord>> changedSince(
    String collection, {
    DateTime? since,
    int limit = 500,
  }) async {
    final result = await _guard(
      _firestore.getCollection(collection, query: _sinceQuery(since, limit)),
    );
    return switch (result) {
      FirestoreSuccess(:final value) => value.map(_toRecord).toList(),
      FirestoreFailure(:final error) => throw RemoteUnavailable(error.message),
    };
  }

  @override
  Stream<List<RemoteRecord>> watchSince(String collection, {DateTime? since}) {
    return _firestore
        .watchCollection(collection, query: _sinceQuery(since, null))
        .map((docs) => docs.map(_toRecord).toList());
  }

  @override
  Future<RemoteRecord?> get(String collection, String id) async {
    final result = await _guard(
      _firestore.getDocument('$collection/$id', forceRefresh: true),
    );
    return switch (result) {
      FirestoreSuccess(:final value) => value == null ? null : _toRecord(value),
      FirestoreFailure(:final error) => throw RemoteUnavailable(error.message),
    };
  }

  @override
  Future<List<RemoteRecord>> where(
    String collection,
    String field,
    Object value, {
    int limit = 10,
  }) async {
    final result = await _guard(
      _firestore.getCollection(
        collection,
        query: JustFirestoreQuery(
          filters: [
            JustFirestoreFilter(field, FilterOperator.isEqualTo, value),
          ],
          limit: limit,
        ),
      ),
    );
    return switch (result) {
      FirestoreSuccess(:final value) => value.map(_toRecord).toList(),
      FirestoreFailure(:final error) => throw RemoteUnavailable(error.message),
    };
  }

  @override
  Future<void> put(String collection, SyncRecord record) async {
    final error = await _guard(
      _firestore.setDocument('$collection/${record.id}', {
        ...record.json,
        _updatedAt: record.updatedAt,
        _deletedAt: record.deletedAt,
        _syncedAt: JustFieldValue.serverTimestamp,
      }),
    );
    if (error != null) throw RemoteUnavailable(error.message);
  }

  JustFirestoreQuery _sinceQuery(DateTime? since, int? limit) =>
      JustFirestoreQuery(
        filters: [
          // A DateTime, so Firestore compares it with the stored timestamp.
          if (since != null)
            JustFirestoreFilter(
              _syncedAt,
              FilterOperator.isGreaterThanOrEqualTo,
              since,
            ),
        ],
        orderBy: const [JustFirestoreOrderBy(_syncedAt)],
        limit: limit,
      );

  Future<T> _guard<T>(Future<T> request) => request.timeout(
    timeout,
    onTimeout: () =>
        throw const RemoteUnavailable('The server did not respond.'),
  );

  static RemoteRecord _toRecord(JustDocument doc) {
    final data = Map<String, dynamic>.of(doc.data);
    final syncedAt = data.remove(_syncedAt) as int?;
    final deletedAt = data.remove(_deletedAt) as int?;
    final updatedAt = data[_updatedAt] as int? ?? 0;
    return RemoteRecord(
      SyncRecord(
        id: doc.id,
        json: {...data, 'id': doc.id},
        updatedAt: updatedAt,
        deletedAt: deletedAt,
      ),
      syncedAt: syncedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(syncedAt),
    );
  }
}
