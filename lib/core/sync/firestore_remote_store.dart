import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../data/local_store.dart';
import 'remote_store.dart';

/// [RemoteStore] over Cloud Firestore.
///
/// Documents hold the entity JSON plus `updatedAt`, `deletedAt` and the
/// server-stamped `syncedAt` that pulls page through.
class FirestoreRemoteStore implements RemoteStore {
  FirestoreRemoteStore(
    this._firestore, {
    this.timeout = const Duration(seconds: 20),
  });

  final FirebaseFirestore _firestore;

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
    final snapshot = await _guard(_sinceQuery(collection, since, limit).get());
    return snapshot.docs.map(_toRecord).toList();
  }

  @override
  Stream<List<RemoteRecord>> watchSince(String collection, {DateTime? since}) {
    return _sinceQuery(collection, since, null)
        .snapshots()
        .map((snapshot) => snapshot.docs.map(_toRecord).toList())
        .handleError((Object e) {
          debugPrint('FirestoreRemoteStore: watching $collection failed ($e)');
        });
  }

  @override
  Future<RemoteRecord?> get(String collection, String id) async {
    final snapshot = await _guard(_firestore.doc('$collection/$id').get());
    return snapshot.exists ? _toRecord(snapshot) : null;
  }

  @override
  Future<List<RemoteRecord>> where(
    String collection,
    String field,
    Object value, {
    int limit = 10,
  }) async {
    final snapshot = await _guard(
      _firestore
          .collection(collection)
          .where(field, isEqualTo: value)
          .limit(limit)
          .get(),
    );
    return snapshot.docs.map(_toRecord).toList();
  }

  @override
  Future<void> put(String collection, SyncRecord record) {
    return _guard(
      _firestore.doc('$collection/${record.id}').set({
        ...record.json,
        _updatedAt: record.updatedAt,
        _deletedAt: record.deletedAt,
        _syncedAt: FieldValue.serverTimestamp(),
      }),
    );
  }

  Query<Map<String, dynamic>> _sinceQuery(
    String collection,
    DateTime? since,
    int? limit,
  ) {
    Query<Map<String, dynamic>> query = _firestore.collection(collection);
    if (since != null) {
      // A DateTime, so Firestore compares it with the stored timestamp.
      query = query.where(_syncedAt, isGreaterThanOrEqualTo: since);
    }
    query = query.orderBy(_syncedAt);
    return limit == null ? query : query.limit(limit);
  }

  /// [request], with every failure, including timeouts, as
  /// [RemoteUnavailable].
  Future<T> _guard<T>(Future<T> request) async {
    try {
      return await request.timeout(
        timeout,
        onTimeout: () =>
            throw const RemoteUnavailable('The server did not respond.'),
      );
    } on RemoteUnavailable {
      rethrow;
    } on FirebaseException catch (e) {
      throw RemoteUnavailable(_message(e.code));
    } catch (e) {
      debugPrint('FirestoreRemoteStore: request failed ($e)');
      throw const RemoteUnavailable('Failed to access data. Please try again.');
    }
  }

  static String _message(String code) => switch (code) {
    'permission-denied' => 'You do not have permission to access this data.',
    'not-found' => 'The requested data was not found.',
    'unavailable' => 'Service temporarily unavailable. Please try again.',
    'deadline-exceeded' => 'Request timed out. Please check your connection.',
    'resource-exhausted' => 'Service limit reached. Please try again later.',
    _ => 'Failed to access data. Please try again.',
  };

  static RemoteRecord _toRecord(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = _plain(snapshot.data() ?? const {}) as Map<String, dynamic>;
    // Null while this device's write has not reached the server yet.
    final syncedAt = data.remove(_syncedAt) as int?;
    final deletedAt = data.remove(_deletedAt) as int?;
    final updatedAt = data[_updatedAt] as int? ?? 0;
    return RemoteRecord(
      SyncRecord(
        id: snapshot.id,
        json: {...data, 'id': snapshot.id},
        updatedAt: updatedAt,
        deletedAt: deletedAt,
      ),
      syncedAt: syncedAt == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(syncedAt),
    );
  }

  /// Firestore values as plain, JSON-safe ones, the way the app stored
  /// them: timestamps become milliseconds since the epoch, references their
  /// path, geo points a `{latitude, longitude}` map and blobs their bytes.
  static Object? _plain(Object? value) => switch (value) {
    Timestamp() => value.millisecondsSinceEpoch,
    DocumentReference() => value.path,
    GeoPoint() => {'latitude': value.latitude, 'longitude': value.longitude},
    Blob() => value.bytes,
    Map() => <String, dynamic>{
      for (final entry in value.entries) '${entry.key}': _plain(entry.value),
    },
    List() => [for (final item in value) _plain(item)],
    _ => value,
  };
}
