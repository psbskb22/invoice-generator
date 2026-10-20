import 'package:flutter_test/flutter_test.dart';
import 'package:invoice_generator/core/database/database_helper.dart';
import 'package:just_database/just_database.dart';

void main() {
  late JustDatabase db;

  setUp(() async {
    db = await JustDatabase.open('schema_test', persist: false);
  });

  tearDown(() => db.close());

  test('creates the companies, invoices and invoice_items tables', () async {
    await DatabaseHelper.createSchema(db);

    expect(
      db.tableNames,
      containsAll(['companies', 'invoices', 'invoice_items']),
    );
    expect(
      db.indexNamesForTable('invoices'),
      containsAll([
        'idx_invoice_id',
        'idx_invoice_userId',
        'idx_invoice_status',
        'idx_invoice_synced',
      ]),
    );
  });

  test('is safe to run on every open', () async {
    await DatabaseHelper.createSchema(db);
    await DatabaseHelper.createSchema(db);

    expect(db.tableNames, contains('companies'));
  });

  test('accepts rows that match the schema', () async {
    await DatabaseHelper.createSchema(db);

    final insert = await db.execute('''
      INSERT INTO invoices (invoiceId, userId, companyId, invoiceNumber,
        invoiceDate, dueDate, customerName, status, createdAt, updatedAt,
        isSynced)
      VALUES ('inv-1', 'u-1', 'c-1', 'INV-2026-0001', 1, 2, 'Acme', 'draft',
        3, 4, 0)
    ''');
    expect(insert.success, isTrue, reason: insert.errorMessage);

    final item = await db.execute('''
      INSERT INTO invoice_items (invoiceId, description, quantity, rate)
      VALUES ('inv-1', 'Consulting', 2.0, 150.0)
    ''');
    expect(item.success, isTrue, reason: item.errorMessage);

    final rows = await db.query(
      "SELECT customerName FROM invoices WHERE invoiceId = 'inv-1'",
    );
    expect(rows.rows.single['customerName'], 'Acme');
  });

  test('deleting an invoice deletes its items', () async {
    await DatabaseHelper.createSchema(db);
    for (final id in ['inv-1', 'inv-2']) {
      await db.execute('''
        INSERT INTO invoices (invoiceId, userId, companyId, invoiceNumber,
          invoiceDate, dueDate, customerName, status, createdAt, updatedAt,
          isSynced)
        VALUES ('$id', 'u-1', 'c-1', '$id', 1, 2, 'Acme', 'draft', 3, 4, 0)
      ''');
      await db.execute(
        "INSERT INTO invoice_items (invoiceId, description, quantity, rate) "
        "VALUES ('$id', 'Line', 1.0, 10.0)",
      );
    }

    await db.execute("DELETE FROM invoices WHERE invoiceId = 'inv-1'");

    final items = await db.query('SELECT invoiceId FROM invoice_items');
    expect(items.rows.map((r) => r['invoiceId']), ['inv-2']);
  });
}
