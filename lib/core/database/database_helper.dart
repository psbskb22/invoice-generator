import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('invoice_generator.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(path, version: 1, onCreate: _createDB);
  }

  Future _createDB(Database db, int version) async {
    const idType = 'INTEGER PRIMARY KEY AUTOINCREMENT';
    const textType = 'TEXT NOT NULL';
    const textTypeNullable = 'TEXT';
    const integerType = 'INTEGER NOT NULL';
    const realType = 'REAL NOT NULL';
    const realTypeNullable = 'REAL';

    // Company table
    await db.execute('''
      CREATE TABLE companies (
        id $idType,
        companyId $textType,
        userId $textType,
        name $textType,
        gstNumber $textTypeNullable,
        logoUrl $textTypeNullable,
        address $textTypeNullable,
        city $textTypeNullable,
        state $textTypeNullable,
        pincode $textTypeNullable,
        country $textTypeNullable,
        phone $textTypeNullable,
        email $textTypeNullable,
        website $textTypeNullable,
        bankName $textTypeNullable,
        accountNumber $textTypeNullable,
        ifscCode $textTypeNullable,
        createdAt $integerType,
        updatedAt $integerType,
        isSynced $integerType
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_company_id ON companies(companyId)
    ''');

    await db.execute('''
      CREATE INDEX idx_company_userId ON companies(userId)
    ''');

    await db.execute('''
      CREATE INDEX idx_company_synced ON companies(isSynced)
    ''');

    // Invoice table
    await db.execute('''
      CREATE TABLE invoices (
        id $idType,
        invoiceId $textType,
        userId $textType,
        companyId $textType,
        invoiceNumber $textType,
        invoiceDate $integerType,
        dueDate $integerType,
        customerName $textType,
        customerEmail $textTypeNullable,
        customerPhone $textTypeNullable,
        customerAddress $textTypeNullable,
        customerGstNumber $textTypeNullable,
        additionalDiscount $realTypeNullable,
        notes $textTypeNullable,
        termsAndConditions $textTypeNullable,
        status $textType,
        createdAt $integerType,
        updatedAt $integerType,
        isSynced $integerType
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_invoice_id ON invoices(invoiceId)
    ''');

    await db.execute('''
      CREATE INDEX idx_invoice_userId ON invoices(userId)
    ''');

    await db.execute('''
      CREATE INDEX idx_invoice_status ON invoices(status)
    ''');

    await db.execute('''
      CREATE INDEX idx_invoice_synced ON invoices(isSynced)
    ''');

    // Invoice items table
    await db.execute('''
      CREATE TABLE invoice_items (
        id $idType,
        invoiceId $textType,
        description $textType,
        quantity $realType,
        rate $realType,
        discount $realTypeNullable,
        taxPercent $realTypeNullable,
        FOREIGN KEY (invoiceId) REFERENCES invoices (invoiceId) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_invoice_item_invoiceId ON invoice_items(invoiceId)
    ''');
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }
}
