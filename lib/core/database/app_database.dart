import 'package:just_database/just_database.dart';

import '../error/exceptions.dart';
import 'schema.dart';
import 'sql.dart';

/// The signed-in user's local database.
///
/// Each account gets its own database, so two people signing in on one
/// device never see each other's data, and signing out just closes it.
class AppDatabase {
  AppDatabase._(this._db);

  final JustDatabase _db;

  static Future<AppDatabase> open(String uid) =>
      _openNamed('invoice_generator_${_safeName(uid)}', persist: true);

  /// A throwaway database for tests.
  static Future<AppDatabase> inMemory() => _openNamed(
    'test_${DateTime.now().microsecondsSinceEpoch}',
    persist: false,
  );

  static Future<AppDatabase> _openNamed(
    String name, {
    required bool persist,
  }) async {
    final database = AppDatabase._(
      await JustDatabase.open(name, persist: persist),
    );
    await database._migrate();
    return database;
  }

  /// Runs a statement that changes data or schema. Throws [CacheException]
  /// when just_database reports a failure.
  Future<QueryResult> execute(String sql) async {
    final result = await _db.execute(sql);
    if (!result.success) {
      throw CacheException('Local database error: ${result.errorMessage}');
    }
    return result;
  }

  /// Runs a `SELECT` and returns its rows.
  Future<List<Map<String, dynamic>>> query(String sql) async {
    final result = await _db.query(sql);
    if (!result.success) {
      throw CacheException('Local database error: ${result.errorMessage}');
    }
    return result.rows;
  }

  /// Waits until every write so far is on disk.
  Future<void> flush() => _db.flush();

  Future<void> close() => _db.close();

  Future<int> schemaVersion() async {
    final rows = await query(
      "SELECT value FROM app_meta WHERE key = 'schema_version'",
    );
    return rows.isEmpty ? 0 : int.parse(rows.single['value'] as String);
  }

  Future<void> _migrate() async {
    // app_meta must exist before the version can be read.
    await execute(Schema.migrations[1]!.first);
    for (
      var version = await schemaVersion() + 1;
      version <= Schema.latest;
      version++
    ) {
      for (final statement in Schema.migrations[version]!) {
        await execute(statement);
      }
      await _setSchemaVersion(version);
    }
  }

  Future<void> _setSchemaVersion(int version) async {
    final updated = await execute(
      'UPDATE app_meta SET value = ${Sql.value('$version')} '
      "WHERE key = 'schema_version'",
    );
    if (updated.affectedRows == 0) {
      await execute(
        "INSERT INTO app_meta (key, value) VALUES ('schema_version', "
        '${Sql.value('$version')})',
      );
    }
  }

  static String _safeName(String uid) =>
      uid.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
}
