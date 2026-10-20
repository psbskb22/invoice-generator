/// SQL literals for just_database, which takes statements as text.
///
/// Strings are quoted with single quotes doubled, so user text such as
/// "O'Brien" or `'; DROP TABLE x; --` stays a value. Only pass table and
/// column names that are constants in code.
abstract final class Sql {
  static String value(Object? value) => switch (value) {
    null => 'NULL',
    bool() => value ? '1' : '0',
    int() || double() => '$value',
    DateTime() => '${value.millisecondsSinceEpoch}',
    _ => "'${value.toString().replaceAll("'", "''")}'",
  };

  /// `(a, b, c)` for an `IN` clause.
  static String list(Iterable<Object?> values) =>
      '(${values.map(value).join(', ')})';
}
