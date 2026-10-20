import '../data/local_store.dart';

/// A record read from the server.
class RemoteRecord {
  const RemoteRecord(this.record, {this.syncedAt});

  final SyncRecord record;

  /// Server time the record was stored; `null` if the server has not
  /// confirmed it yet.
  final DateTime? syncedAt;
}

/// The server could not be reached or refused the request.
class RemoteUnavailable implements Exception {
  const RemoteUnavailable(this.message);

  final String message;

  @override
  String toString() => 'RemoteUnavailable: $message';
}

/// What the sync engine needs from the server. Implemented over Firestore
/// in production and in memory in tests.
///
/// Every method throws [RemoteUnavailable] on failure.
abstract interface class RemoteStore {
  /// Records in [collection] stored at or after [since] (server time),
  /// oldest first, at most [limit].
  Future<List<RemoteRecord>> changedSince(
    String collection, {
    DateTime? since,
    int limit,
  });

  /// [changedSince] that keeps emitting the matching records as they change.
  Stream<List<RemoteRecord>> watchSince(String collection, {DateTime? since});

  /// The record at `collection/id`, or `null` if there is none.
  Future<RemoteRecord?> get(String collection, String id);

  /// Records in [collection] whose [field] equals [value].
  Future<List<RemoteRecord>> where(
    String collection,
    String field,
    Object value, {
    int limit,
  });

  /// Writes [record] to `collection/id`, stamped with the server time.
  Future<void> put(String collection, SyncRecord record);
}
