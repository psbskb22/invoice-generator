import 'package:flutter/foundation.dart';
import 'package:just_database/just_database.dart';

import '../error/exceptions.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Future<JustDatabase>? _database;

  DatabaseHelper._init();

  Future<JustDatabase> get database =>
      _database ??= _initDB('invoice_generator');

  Future<JustDatabase> _initDB(String name) async {
    final db = await JustDatabase.open(name);
    await createSchema(db);
    return db;
  }

  /// Creates the tables and indexes that do not exist yet.
  ///
  /// Every statement is idempotent, so this is safe on each open — the
  /// equivalent of a version 1 `onCreate`.
  @visibleForTesting
  static Future<void> createSchema(JustDatabase db) async {
    for (final statement in _schema) {
      final result = await db.execute(statement);
      if (!result.success) {
        throw CacheException(
          'Failed to create the local database: ${result.errorMessage}',
        );
      }
    }
  }

  static const _idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
  static const _textType = 'TEXT NOT NULL';
  static const _textTypeNullable = 'TEXT';
  static const _integerType = 'INTEGER NOT NULL';
  static const _realType = 'REAL NOT NULL';
  static const _realTypeNullable = 'REAL';

  static const List<String> _schema = [
    // Company table
    '''
      CREATE TABLE IF NOT EXISTS companies (
        id $_idType,
        companyId $_textType,
        userId $_textType,
        name $_textType,
        gstNumber $_textTypeNullable,
        logoUrl $_textTypeNullable,
        address $_textTypeNullable,
        city $_textTypeNullable,
        state $_textTypeNullable,
        pincode $_textTypeNullable,
        country $_textTypeNullable,
        phone $_textTypeNullable,
        email $_textTypeNullable,
        website $_textTypeNullable,
        bankName $_textTypeNullable,
        accountNumber $_textTypeNullable,
        ifscCode $_textTypeNullable,
        createdAt $_integerType,
        updatedAt $_integerType,
        isSynced $_integerType
      )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_company_id ON companies(companyId)',
    'CREATE INDEX IF NOT EXISTS idx_company_userId ON companies(userId)',
    'CREATE INDEX IF NOT EXISTS idx_company_synced ON companies(isSynced)',

    // Invoice table
    '''
      CREATE TABLE IF NOT EXISTS invoices (
        id $_idType,
        invoiceId $_textType,
        userId $_textType,
        companyId $_textType,
        invoiceNumber $_textType,
        invoiceDate $_integerType,
        dueDate $_integerType,
        customerName $_textType,
        customerEmail $_textTypeNullable,
        customerPhone $_textTypeNullable,
        customerAddress $_textTypeNullable,
        customerGstNumber $_textTypeNullable,
        additionalDiscount $_realTypeNullable,
        notes $_textTypeNullable,
        termsAndConditions $_textTypeNullable,
        status $_textType,
        createdAt $_integerType,
        updatedAt $_integerType,
        isSynced $_integerType
      )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_invoice_id ON invoices(invoiceId)',
    'CREATE INDEX IF NOT EXISTS idx_invoice_userId ON invoices(userId)',
    'CREATE INDEX IF NOT EXISTS idx_invoice_status ON invoices(status)',
    'CREATE INDEX IF NOT EXISTS idx_invoice_synced ON invoices(isSynced)',

    // Invoice items table
    '''
      CREATE TABLE IF NOT EXISTS invoice_items (
        id $_idType,
        invoiceId $_textType,
        description $_textType,
        quantity $_realType,
        rate $_realType,
        discount $_realTypeNullable,
        taxPercent $_realTypeNullable,
        FOREIGN KEY (invoiceId) REFERENCES invoices (invoiceId)
      )
    ''',
    'CREATE INDEX IF NOT EXISTS idx_invoice_item_invoiceId ON invoice_items(invoiceId)',
    // just_database does not support ON DELETE CASCADE; a trigger does the same.
    '''
      CREATE TRIGGER IF NOT EXISTS trg_invoice_items_cascade
      AFTER DELETE ON invoices
      BEGIN
        DELETE FROM invoice_items WHERE invoiceId = OLD.invoiceId;
      END
    ''',
  ];

  Future<void> close() async {
    final pending = _database;
    if (pending == null) return;
    _database = null;
    await (await pending).close();
  }
}
