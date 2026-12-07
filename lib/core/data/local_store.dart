import 'dart:convert';

import 'package:just_signals/just_signals.dart';

import '../database/app_database.dart';
import '../database/sql.dart';

/// How one entity type is stored: its table, JSON mapping and the columns
/// the app filters or sorts on.
class StoreSpec<T> {
  const StoreSpec({
    required this.table,
    required this.fromJson,
    required this.toJson,
    this.columns = const {},
  });

  /// Local table, and the Firestore collection it syncs with.
  final String table;
  final T Function(Map<String, dynamic> json) fromJson;

  /// Must include `id`. `updatedAt` is filled in by the store.
  final Map<String, dynamic> Function(T entity) toJson;

  /// Extra columns, each read from the record's JSON.
  final Map<String, Object? Function(Map<String, dynamic> json)> columns;
}

/// A record as it travels between the local database and the server.
class SyncRecord {
  const SyncRecord({
    required this.id,
    required this.json,
    required this.updatedAt,
    this.deletedAt,
  });

  final String id;

  /// The entity's JSON, without sync fields.
  final Map<String, dynamic> json;

  /// Device time of the last change, in epoch milliseconds. Decides
  /// conflicts: the newer change wins.
  final int updatedAt;

  /// Set when the record was deleted (kept as a tombstone so the deletion
  /// reaches other devices).
  final int? deletedAt;

  bool get isDeleted => deletedAt != null;
}

/// One entity type in the local database.
///
/// Each row keeps the entity as JSON in `data`, the [StoreSpec.columns], and
/// sync bookkeeping. Deletions are tombstones. Every change, local or synced,
/// bumps [revision] so screens can reload.
class LocalStore<T> {
  LocalStore(this._db, this.spec, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final StoreSpec<T> spec;
  final DateTime Function() _clock;

  final Signal<int> revision = Signal(0);

  /// Bumps only on local saves and deletes, so the sync engine can push soon
  /// after an edit without reacting to the changes it applied itself.
  final Signal<int> localEdits = Signal(0);

  String get table => spec.table;

  // ── Reads ────────────────────────────────────────────────────────────────

  Future<T?> byId(String id) async {
    final rows = await _db.query(
      'SELECT data FROM $table WHERE id = ${Sql.value(id)} '
      'AND deleted_at IS NULL',
    );
    return rows.isEmpty ? null : _decode(rows.single);
  }

  /// Live records matching [where] (SQL over this table's columns).
  Future<List<T>> find({
    String? where,
    String? orderBy,
    int? limit,
    int? offset,
  }) async {
    final rows = await _db.query(
      'SELECT * FROM $table WHERE deleted_at IS NULL'
      '${where == null ? '' : ' AND ($where)'}'
      '${orderBy == null ? '' : ' ORDER BY $orderBy'}'
      '${limit == null ? '' : ' LIMIT $limit'}'
      '${offset == null ? '' : ' OFFSET $offset'}',
    );
    return rows.map(_decode).toList();
  }

  /// Ids of the live records.
  Future<List<String>> ids() async {
    final rows = await _db.query(
      'SELECT id FROM $table WHERE deleted_at IS NULL',
    );
    return [for (final row in rows) row['id'] as String];
  }

  Future<int> count({String? where}) async {
    final rows = await _db.query(
      'SELECT COUNT(*) AS n FROM $table WHERE deleted_at IS NULL'
      '${where == null ? '' : ' AND ($where)'}',
    );
    return (rows.single['n'] as num).toInt();
  }

  // ── Local changes ────────────────────────────────────────────────────────

  /// Saves [entity] as a local change, to be pushed by the sync engine.
  Future<void> save(T entity) async {
    final json = spec.toJson(entity);
    final now = _clock().millisecondsSinceEpoch;
    await _write(
      SyncRecord(
        id: json['id'] as String,
        json: {...json, 'updatedAt': now},
        updatedAt: now,
      ),
      dirty: true,
    );
    revision.value++;
    localEdits.value++;
  }

  /// Deletes the record locally and, after the next sync, everywhere.
  Future<void> delete(String id) async {
    final rows = await _db.query(
      'SELECT data FROM $table WHERE id = ${Sql.value(id)}',
    );
    if (rows.isEmpty) return;
    final now = _clock().millisecondsSinceEpoch;
    await _write(
      SyncRecord(
        id: id,
        json: {
          ...jsonDecode(rows.single['data'] as String) as Map<String, dynamic>,
          'updatedAt': now,
        },
        updatedAt: now,
        deletedAt: now,
      ),
      dirty: true,
    );
    revision.value++;
    localEdits.value++;
  }

  // ── Sync ─────────────────────────────────────────────────────────────────

  /// Local changes not pushed yet, oldest first.
  Future<List<SyncRecord>> pending({int limit = 200}) async {
    final rows = await _db.query(
      'SELECT id, data, updated_at, deleted_at FROM $table WHERE dirty = 1 '
      'ORDER BY updated_at LIMIT $limit',
    );
    return [
      for (final row in rows)
        SyncRecord(
          id: row['id'] as String,
          json: jsonDecode(row['data'] as String) as Map<String, dynamic>,
          updatedAt: (row['updated_at'] as num).toInt(),
          deletedAt: (row['deleted_at'] as num?)?.toInt(),
        ),
    ];
  }

  Future<int> pendingCount() async {
    final rows = await _db.query(
      'SELECT COUNT(*) AS n FROM $table WHERE dirty = 1',
    );
    return (rows.single['n'] as num).toInt();
  }

  /// Marks [record] as pushed, unless it changed again since it was read.
  Future<void> markPushed(SyncRecord record) async {
    await _db.execute(
      'UPDATE $table SET dirty = 0 WHERE id = ${Sql.value(record.id)} '
      'AND updated_at = ${record.updatedAt}',
    );
  }

  /// Applies a change from the server when it is newer than the local copy.
  /// Returns whether anything changed. Does not bump [revision]; call
  /// [notifyChanged] once after a batch.
  Future<bool> applyRemote(SyncRecord record) async {
    final rows = await _db.query(
      'SELECT updated_at FROM $table WHERE id = ${Sql.value(record.id)}',
    );
    if (rows.isNotEmpty &&
        (rows.single['updated_at'] as num).toInt() >= record.updatedAt) {
      return false;
    }
    await _write(record, dirty: false);
    return true;
  }

  void notifyChanged() => revision.value++;

  // ── Helpers ──────────────────────────────────────────────────────────────

  T _decode(Map<String, dynamic> row) =>
      spec.fromJson(jsonDecode(row['data'] as String) as Map<String, dynamic>);

  Future<void> _write(SyncRecord record, {required bool dirty}) async {
    final values = <String, Object?>{
      'data': jsonEncode(record.json),
      'updated_at': record.updatedAt,
      'deleted_at': record.deletedAt,
      'dirty': dirty,
      for (final column in spec.columns.entries)
        column.key: column.value(record.json),
    };
    final updated = await _db.execute(
      'UPDATE $table SET '
      '${values.entries.map((e) => '${e.key} = ${Sql.value(e.value)}').join(', ')} '
      'WHERE id = ${Sql.value(record.id)}',
    );
    if (updated.affectedRows == 0) {
      await _db.execute(
        'INSERT INTO $table (id, ${values.keys.join(', ')}) '
        'VALUES (${Sql.value(record.id)}, '
        '${values.values.map(Sql.value).join(', ')})',
      );
    }
  }
}
