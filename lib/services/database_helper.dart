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
      onConfigure: (db) async {
        // Ensure ON DELETE CASCADE is enforced for customer deletions
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onOpen: (db) async {
        // High-performance B-tree indexes for instant querying with zero lag
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_cust ON transactions(customer_id);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_date ON transactions(created_at);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_type ON transactions(type);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_cust_bal ON customers(current_balance);');

        // Clean out legacy sample demo customers if present
        await db.delete('transactions', where: "customer_name IN ('አበበ ከበደ', 'ወ/ሮ አልማዝ')");
        await db.delete('customers', where: "name IN ('አበበ ከበደ', 'ወ/ሮ አልማዝ')");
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

    final custStats = results[0].first;
    final txnStats = results[1].first;
    final recentList = results[2].map((e) => TransactionRecord.fromMap(e)).toList();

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

  /// Total count of all recorded transactions
  Future<int> getTransactionCount() async {
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM transactions');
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

  /// Get all transactions (used for full backups)
  Future<List<TransactionRecord>> getAllTransactions() async {
    final db = await instance.database;
    final result = await db.query(
      'transactions',
      orderBy: 'created_at DESC',
    );
    return result.map((e) => TransactionRecord.fromMap(e)).toList();
  }

  /// Get all customers
  Future<List<Customer>> getAllCustomers() async {
    final db = await instance.database;
    final result = await db.query('customers', orderBy: 'current_balance DESC, name ASC');
    return result.map((e) => Customer.fromMap(e)).toList();
  }

  /// Get high-risk customers (debts untouched for 30+ days)
  Future<List<Customer>> getHighRiskCustomers() async {
    final db = await instance.database;
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30)).toIso8601String();

    // Get customers with outstanding debt who haven't had a transaction in 30+ days
    final result = await db.rawQuery('''
      SELECT c.*
      FROM customers c
      WHERE c.current_balance > 0
      AND NOT EXISTS (
        SELECT 1 FROM transactions t
        WHERE t.customer_id = c.id
        AND t.created_at > ?
      )
      ORDER BY c.current_balance DESC
    ''', [thirtyDaysAgo]);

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

    return await db.transaction((txn) async {
      final customerId = await txn.insert('customers', {
        'name': name,
        'phone': phone,
        'nickname': nickname,
        'current_balance': initialDebt,
        'created_at': now.toIso8601String(),
      });

      // If migrating an existing debt from paper, record an initial credit transaction
      if (initialDebt > 0) {
        await txn.insert('transactions', {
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
    });
  }

  /// Delete customer (and cascading transactions)
  Future<int> deleteCustomer(int id) async {
    final db = await instance.database;
    return await db.transaction((txn) async {
      await txn.delete('transactions', where: 'customer_id = ?', whereArgs: [id]);
      return await txn.delete('customers', where: 'id = ?', whereArgs: [id]);
    });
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
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('customers');
    });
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
