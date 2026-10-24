import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';

/// DatabaseHelper: Manages the local SQLite database for Beder.
/// Runs 100% offline on the phone.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('beder_ledger.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
      onOpen: (db) async {
        // High-performance B-tree indexes for instant querying with zero lag
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_cust ON transactions(customer_id);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_date ON transactions(created_at);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_type ON transactions(type);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_cust_bal ON customers(current_balance);');
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    // 1. Customers Table
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        nickname TEXT,
        current_balance REAL NOT NULL DEFAULT 0.0,
        created_at TEXT NOT NULL
      )
    ''');

    // 2. Transactions Table
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        customer_name TEXT NOT NULL,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        note TEXT,
        payment_method TEXT NOT NULL DEFAULT 'cash',
        created_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE CASCADE
      )
    ''');

    // Add a couple of initial sample customers so the shopkeeper sees a real ledger immediately!
    final now = DateTime.now();
    final customer1Id = await db.insert('customers', {
      'name': 'አበበ ከበደ',
      'phone': '0911223344',
      'nickname': 'ባለታክሲው',
      'current_balance': 350.0,
      'created_at': now.toIso8601String(),
    });

    final customer2Id = await db.insert('customers', {
      'name': 'ወ/ሮ አልማዝ',
      'phone': '0922334455',
      'nickname': 'ከአንደኛ ደረጃ ት/ቤት ጀርባ',
      'current_balance': 180.0,
      'created_at': now.toIso8601String(),
    });

    // Sample initial credit transactions
    await db.insert('transactions', {
      'customer_id': customer1Id,
      'customer_name': 'አበበ ከበደ',
      'type': 'credit',
      'amount': 350.0,
      'note': 'ዘይት እና ስኳር',
      'payment_method': 'cash',
      'created_at': now.toIso8601String(),
    });

    await db.insert('transactions', {
      'customer_id': customer2Id,
      'customer_name': 'ወ/ሮ አልማዝ',
      'type': 'credit',
      'amount': 180.0,
      'note': 'ሳሙና እና ሻይ ቅጠል',
      'payment_method': 'cash',
      'created_at': now.toIso8601String(),
    });
  }

  // --- DASHBOARD METRICS ---

  /// Consolidated high-performance query: loads all dashboard metrics in parallel
  Future<Map<String, dynamic>> getDashboardMetrics() async {
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    final results = await Future.wait([
      db.rawQuery('SELECT SUM(current_balance) as total, COUNT(CASE WHEN current_balance > 0 THEN 1 END) as debtors FROM customers WHERE current_balance > 0'),
      db.rawQuery("SELECT SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END) as collected, SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END) as credit FROM transactions WHERE created_at LIKE ?", ['$todayStr%']),
      db.query('transactions', orderBy: 'created_at DESC', limit: 8),
    ]);

    final custStats = (results[0] as List<Map<String, Object?>>).first;
    final txnStats = (results[1] as List<Map<String, Object?>>).first;
    final recentList = (results[2] as List<Map<String, Object?>>).map((e) => TransactionRecord.fromMap(e)).toList();

    return {
      'totalDebt': (custStats['total'] as num?)?.toDouble() ?? 0.0,
      'debtorsCount': (custStats['debtors'] as num?)?.toInt() ?? 0,
      'todayCollected': (txnStats['collected'] as num?)?.toDouble() ?? 0.0,
      'todayCredit': (txnStats['credit'] as num?)?.toDouble() ?? 0.0,
      'recentTransactions': recentList,
    };
  }

  /// Total unpaid credit across all customers
  Future<double> getTotalOutstandingDebt() async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT SUM(current_balance) as total FROM customers WHERE current_balance > 0',
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Total repayments collected today
  Future<double> getTodayCollected() async {
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE type = 'payment' AND created_at LIKE ?",
      ['$todayStr%'],
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Total new credit given today
  Future<double> getTodayCreditGiven() async {
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE type = 'credit' AND created_at LIKE ?",
      ['$todayStr%'],
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Count of active debtors (people who currently owe money)
  Future<int> getActiveDebtorsCount() async {
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM customers WHERE current_balance > 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Get recent transactions for the dashboard feed
  Future<List<TransactionRecord>> getRecentTransactions({int limit = 10}) async {
    final db = await instance.database;
    final result = await db.query(
      'transactions',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return result.map((e) => TransactionRecord.fromMap(e)).toList();
  }

  /// Get all customers
  Future<List<Customer>> getAllCustomers() async {
    final db = await instance.database;
    final result = await db.query('customers', orderBy: 'current_balance DESC, name ASC');
    return result.map((e) => Customer.fromMap(e)).toList();
  }

  /// Add a new customer (with optional initial paper debt migration)
  Future<int> addCustomer({
    required String name,
    String? phone,
    String? nickname,
    double initialDebt = 0.0,
  }) async {
    final db = await instance.database;
    final now = DateTime.now();

    final customerId = await db.insert('customers', {
      'name': name,
      'phone': phone,
      'nickname': nickname,
      'current_balance': initialDebt,
      'created_at': now.toIso8601String(),
    });

    // If migrating an existing debt from paper, record an initial credit transaction
    if (initialDebt > 0) {
      await db.insert('transactions', {
        'customer_id': customerId,
        'customer_name': name,
        'type': 'credit',
        'amount': initialDebt,
        'note': 'Initial Debt / Liqii Duraanii',
        'payment_method': 'cash',
        'created_at': now.toIso8601String(),
      });
    }

    return customerId;
  }

  /// Delete customer
  Future<int> deleteCustomer(int id) async {
    final db = await instance.database;
    return await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  /// Record a new Credit transaction (adds to customer's balance)
  Future<int> recordCreditTransaction({
    required int customerId,
    required String customerName,
    required double amount,
    String? note,
  }) async {
    final db = await instance.database;
    final now = DateTime.now();

    return await db.transaction((txn) async {
      // 1. Insert transaction record
      final txId = await txn.insert('transactions', {
        'customer_id': customerId,
        'customer_name': customerName,
        'type': 'credit',
        'amount': amount,
        'note': note,
        'payment_method': 'cash',
        'created_at': now.toIso8601String(),
      });

      // 2. Increment customer balance
      await txn.rawUpdate(
        'UPDATE customers SET current_balance = current_balance + ? WHERE id = ?',
        [amount, customerId],
      );

      return txId;
    });
  }

  /// Record a new Payment transaction (reduces customer's balance)
  Future<int> recordPaymentTransaction({
    required int customerId,
    required String customerName,
    required double amount,
    String? note,
    String paymentMethod = 'cash',
  }) async {
    final db = await instance.database;
    final now = DateTime.now();

    return await db.transaction((txn) async {
      // 1. Insert transaction record
      final txId = await txn.insert('transactions', {
        'customer_id': customerId,
        'customer_name': customerName,
        'type': 'payment',
        'amount': amount,
        'note': note,
        'payment_method': paymentMethod,
        'created_at': now.toIso8601String(),
      });

      // 2. Decrement customer balance
      await txn.rawUpdate(
        'UPDATE customers SET current_balance = current_balance - ? WHERE id = ?',
        [amount, customerId],
      );

      return txId;
    });
  }

  /// Delete all data for fresh reset
  Future<void> resetDatabase() async {
    final db = await instance.database;
    await db.delete('transactions');
    await db.delete('customers');
  }

  /// Get all transactions for a specific customer
  Future<List<TransactionRecord>> getCustomerTransactions(int customerId) async {
    final db = await instance.database;
    final result = await db.query(
      'transactions',
      where: 'customer_id = ?',
      whereArgs: [customerId],
      orderBy: 'created_at DESC',
    );
    return result.map((e) => TransactionRecord.fromMap(e)).toList();
  }

  /// Get fresh single customer data
  Future<Customer?> getCustomerById(int customerId) async {
    final db = await instance.database;
    final result = await db.query(
      'customers',
      where: 'id = ?',
      whereArgs: [customerId],
      limit: 1,
    );
    if (result.isNotEmpty) {
      return Customer.fromMap(result.first);
    }
    return null;
  }
}
