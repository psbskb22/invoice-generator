/// Local database schema, by version.
///
/// Every statement is idempotent, so a version that was interrupted half way
/// simply runs again on the next start. just_database's own migration runner
/// is not used because it is unavailable in the web OPFS worker mode.
abstract final class Schema {
  static const latest = 1;

  /// Columns every synced table has: the record as JSON plus sync bookkeeping.
  /// `dirty` marks local changes the sync engine has not pushed yet.
  static const _syncColumns = '''
    data TEXT NOT NULL,
    updated_at INTEGER NOT NULL,
    deleted_at INTEGER,
    dirty INTEGER NOT NULL DEFAULT 0''';

  static final Map<int, List<String>> migrations = {
    1: [
      'CREATE TABLE IF NOT EXISTS app_meta (key TEXT PRIMARY KEY, value TEXT)',
      // Server time each collection has been pulled up to.
      'CREATE TABLE IF NOT EXISTS sync_cursors '
          '(collection TEXT PRIMARY KEY, pulled_until INTEGER NOT NULL)',
      '''
      CREATE TABLE IF NOT EXISTS businesses (
        id TEXT PRIMARY KEY,
        owner_uid TEXT NOT NULL,
        $_syncColumns
      )''',
      '''
      CREATE TABLE IF NOT EXISTS customers (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        gstin TEXT,
        phone TEXT,
        email TEXT,
        $_syncColumns
      )''',
      '''
      CREATE TABLE IF NOT EXISTS items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        hsn_sac TEXT,
        $_syncColumns
      )''',
      '''
      CREATE TABLE IF NOT EXISTS documents (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        number TEXT,
        status TEXT NOT NULL,
        customer_id TEXT,
        issue_date INTEGER NOT NULL,
        due_date INTEGER,
        total INTEGER NOT NULL,
        related_id TEXT,
        $_syncColumns
      )''',
      '''
      CREATE TABLE IF NOT EXISTS payments (
        id TEXT PRIMARY KEY,
        document_id TEXT NOT NULL,
        customer_id TEXT,
        date INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        $_syncColumns
      )''',
      '''
      CREATE TABLE IF NOT EXISTS recurring (
        id TEXT PRIMARY KEY,
        customer_id TEXT,
        next_run INTEGER,
        active INTEGER NOT NULL,
        $_syncColumns
      )''',
      'CREATE INDEX IF NOT EXISTS idx_customers_name ON customers(name)',
      'CREATE INDEX IF NOT EXISTS idx_items_name ON items(name)',
      'CREATE INDEX IF NOT EXISTS idx_documents_type ON documents(type)',
      'CREATE INDEX IF NOT EXISTS idx_documents_customer ON documents(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_documents_issue_date ON documents(issue_date)',
      'CREATE INDEX IF NOT EXISTS idx_payments_document ON payments(document_id)',
      for (final table in syncedTables)
        'CREATE INDEX IF NOT EXISTS idx_${table}_dirty ON $table(dirty)',
    ],
  };

  static const syncedTables = [
    'businesses',
    'customers',
    'items',
    'documents',
    'payments',
    'recurring',
  ];
}
