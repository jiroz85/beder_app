import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';
import 'web_ledger_store.dart';

/// Parsed & validated backup payload ready to restore into SQLite.
class BackupPayload {
  final List<Customer> customers;
  final List<TransactionRecord> transactions;

  const BackupPayload({
    required this.customers,
    required this.transactions,
  });
}

/// Summary totals for a customer's ledger profile (excluding reversed mistakes).
class CustomerLedgerSummary {
  final double totalCredit;
  final double totalRepaid;

  const CustomerLedgerSummary({
    required this.totalCredit,
    required this.totalRepaid,
  });
}

/// DatabaseHelper: Manages the local SQLite database for Beder.
/// Runs 100% offline on the phone.
class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;
  static final WebLedgerStore _webStore = WebLedgerStore();

  static const String _unreversedFilter =
      'reversed_tx_id IS NULL AND id NOT IN (SELECT reversed_tx_id FROM transactions WHERE reversed_tx_id IS NOT NULL)';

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
      version: 3,
      onConfigure: (db) async {
        // Ensure ON DELETE CASCADE is enforced for customer deletions
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
      onOpen: (db) async {
        // High-performance B-tree indexes for instant querying with zero lag
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_cust ON transactions(customer_id);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_date ON transactions(created_at);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_type ON transactions(type);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_txn_rev ON transactions(reversed_tx_id);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_cust_bal ON customers(current_balance);');
        await db.execute('CREATE INDEX IF NOT EXISTS idx_cust_arch ON customers(is_archived);');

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
        is_archived INTEGER NOT NULL DEFAULT 0,
        last_reminded_at TEXT,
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
        reversed_tx_id INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN reversed_tx_id INTEGER',
      );
    }
    if (oldVersion < 3) {
      await db.execute(
        'ALTER TABLE customers ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute(
        'ALTER TABLE customers ADD COLUMN last_reminded_at TEXT',
      );
    }
  }

  // --- DASHBOARD METRICS ---

  /// Consolidated high-performance query: loads all dashboard metrics in parallel
  Future<Map<String, dynamic>> getDashboardMetrics() async {
    if (kIsWeb) return _webStore.getDashboardMetrics();
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    final results = await Future.wait([
      db.rawQuery('SELECT SUM(current_balance) as total, COUNT(CASE WHEN current_balance > 0 THEN 1 END) as debtors FROM customers WHERE current_balance > 0'),
      db.rawQuery(
        "SELECT SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END) as collected, SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END) as credit FROM transactions WHERE created_at LIKE ? AND $_unreversedFilter",
        ['$todayStr%'],
      ),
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
    if (kIsWeb) return _webStore.getTotalOutstandingDebt();
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT SUM(current_balance) as total FROM customers WHERE current_balance > 0',
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Total repayments collected today (excluding reversed mistakes)
  Future<double> getTodayCollected() async {
    if (kIsWeb) return _webStore.getTodayCollected();
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE type = 'payment' AND created_at LIKE ? AND $_unreversedFilter",
      ['$todayStr%'],
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Total new credit given today (excluding reversed mistakes)
  Future<double> getTodayCreditGiven() async {
    if (kIsWeb) return _webStore.getTodayCreditGiven();
    final db = await instance.database;
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);
    final result = await db.rawQuery(
      "SELECT SUM(amount) as total FROM transactions WHERE type = 'credit' AND created_at LIKE ? AND $_unreversedFilter",
      ['$todayStr%'],
    );
    final val = result.first['total'];
    return val != null ? (val as num).toDouble() : 0.0;
  }

  /// Count of active debtors (people who currently owe money)
  Future<int> getActiveDebtorsCount() async {
    if (kIsWeb) return _webStore.getActiveDebtorsCount();
    final db = await instance.database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM customers WHERE current_balance > 0',
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Total count of all recorded transactions
  Future<int> getTransactionCount() async {
    if (kIsWeb) return _webStore.getTransactionCount();
    final db = await instance.database;
    final result = await db.rawQuery('SELECT COUNT(*) as count FROM transactions');
    return Sqflite.firstIntValue(result) ?? 0;
  }

  /// Get recent transactions for the dashboard feed
  Future<List<TransactionRecord>> getRecentTransactions({int limit = 10}) async {
    if (kIsWeb) return _webStore.getRecentTransactions(limit: limit);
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
    if (kIsWeb) return _webStore.getAllTransactions();
    final db = await instance.database;
    final result = await db.query(
      'transactions',
      orderBy: 'created_at DESC',
    );
    return result.map((e) => TransactionRecord.fromMap(e)).toList();
  }

  /// Get all customers (optionally excluding archived ones)
  Future<List<Customer>> getAllCustomers({bool includeArchived = false}) async {
    if (kIsWeb) return _webStore.getAllCustomers(includeArchived: includeArchived);
    final db = await instance.database;
    final result = await db.query(
      'customers',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'current_balance DESC, name ASC',
    );
    return result.map((e) => Customer.fromMap(e)).toList();
  }

  /// Map of customerId -> latest transaction timestamp for sorting.
  Future<Map<int, DateTime>> getCustomerLastActivityMap() async {
    if (kIsWeb) return _webStore.getCustomerLastActivityMap();
    final db = await instance.database;
    final rows = await db.rawQuery(
      'SELECT customer_id, MAX(created_at) as last_tx FROM transactions GROUP BY customer_id',
    );
    final map = <int, DateTime>{};
    for (final row in rows) {
      final id = row['customer_id'] as int?;
      final lastTx = row['last_tx'] as String?;
      if (id != null && lastTx != null && lastTx.isNotEmpty) {
        map[id] = DateTime.parse(lastTx);
      }
    }
    return map;
  }

  /// Archive or restore a customer without deleting financial history.
  Future<void> setCustomerArchived(int customerId, bool archived) async {
    if (kIsWeb) return _webStore.setCustomerArchived(customerId, archived);
    final db = await instance.database;
    await db.update(
      'customers',
      {'is_archived': archived ? 1 : 0},
      where: 'id = ?',
      whereArgs: [customerId],
    );
  }

  /// Record the timestamp when a payment reminder was sent.
  Future<void> recordCustomerReminder(int customerId) async {
    if (kIsWeb) return _webStore.recordCustomerReminder(customerId);
    final db = await instance.database;
    await db.update(
      'customers',
      {'last_reminded_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [customerId],
    );
  }

  /// Total historical credit and total repayments for a customer (excluding reversed pairs).
  Future<CustomerLedgerSummary> getCustomerLedgerSummary(int customerId) async {
    if (kIsWeb) return _webStore.getCustomerLedgerSummary(customerId);
    final db = await instance.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        SUM(CASE WHEN type = 'credit' THEN amount ELSE 0 END) as total_credit,
        SUM(CASE WHEN type = 'payment' THEN amount ELSE 0 END) as total_repaid
      FROM transactions
      WHERE customer_id = ? AND $_unreversedFilter
      ''',
      [customerId],
    );
    final row = rows.first;
    return CustomerLedgerSummary(
      totalCredit: (row['total_credit'] as num?)?.toDouble() ?? 0.0,
      totalRepaid: (row['total_repaid'] as num?)?.toDouble() ?? 0.0,
    );
  }

  /// Get high-risk customers (debts untouched for 30+ days)
  Future<List<Customer>> getHighRiskCustomers() async {
    if (kIsWeb) return _webStore.getHighRiskCustomers();
    final db = await instance.database;
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30)).toIso8601String();

    // Get active customers with outstanding debt who haven't had a transaction in 30+ days
    final result = await db.rawQuery('''
      SELECT c.*
      FROM customers c
      WHERE c.is_archived = 0
      AND c.current_balance > 0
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
    if (kIsWeb) {
      return _webStore.addCustomer(
        name: name,
        phone: phone,
        nickname: nickname,
        initialDebt: initialDebt,
      );
    }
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
    if (kIsWeb) return _webStore.deleteCustomer(id);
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
    if (kIsWeb) {
      return _webStore.recordCreditTransaction(
        customerId: customerId,
        customerName: customerName,
        amount: amount,
        note: note,
      );
    }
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
    if (kIsWeb) {
      return _webStore.recordPaymentTransaction(
        customerId: customerId,
        customerName: customerName,
        amount: amount,
        note: note,
        paymentMethod: paymentMethod,
      );
    }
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

  /// Checks if an identical unreversed payment amount was recorded recently (default: 60s).
  Future<TransactionRecord?> findRecentDuplicatePayment({
    required int customerId,
    required double amount,
    Duration window = const Duration(seconds: 60),
  }) async {
    if (kIsWeb) {
      return _webStore.findRecentDuplicatePayment(
        customerId: customerId,
        amount: amount,
        window: window,
      );
    }
    final db = await instance.database;
    final cutoff = DateTime.now().subtract(window).toIso8601String();
    final rows = await db.query(
      'transactions',
      where:
          "customer_id = ? AND type = 'payment' AND created_at >= ? AND $_unreversedFilter",
      whereArgs: [customerId, cutoff],
      orderBy: 'created_at DESC',
    );

    for (final row in rows) {
      final tx = TransactionRecord.fromMap(row);
      if ((tx.amount - amount).abs() < 0.001) {
        return tx;
      }
    }
    return null;
  }

  /// Records a non-destructive offsetting correction for an existing transaction.
  Future<int> reverseTransaction(
    TransactionRecord original, {
    String? reason,
  }) async {
    if (kIsWeb) return _webStore.reverseTransaction(original, reason: reason);
    if (original.id == null) {
      throw ArgumentError('Cannot reverse a transaction without an ID.');
    }
    if (original.isReversal) {
      throw StateError('Cannot reverse a reversal transaction.');
    }

    final db = await instance.database;
    final now = DateTime.now();

    return await db.transaction((txn) async {
      final existing = await txn.query(
        'transactions',
        columns: ['id'],
        where: 'reversed_tx_id = ?',
        whereArgs: [original.id],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw StateError('Transaction has already been reversed.');
      }

      final isCredit = original.type == 'credit';
      final offsettingType = isCredit ? 'payment' : 'credit';
      final balanceDelta = isCredit ? -original.amount : original.amount;
      final cleanReason = reason?.trim();
      final noteText = (cleanReason != null && cleanReason.isNotEmpty)
          ? cleanReason
          : 'Reversal / Correction';

      final reversalId = await txn.insert('transactions', {
        'customer_id': original.customerId,
        'customer_name': original.customerName,
        'type': offsettingType,
        'amount': original.amount,
        'note': noteText,
        'payment_method': original.paymentMethod,
        'reversed_tx_id': original.id,
        'created_at': now.toIso8601String(),
      });

      await txn.rawUpdate(
        'UPDATE customers SET current_balance = current_balance + ? WHERE id = ?',
        [balanceDelta, original.customerId],
      );

      return reversalId;
    });
  }

  /// Validates and parses an exported backup JSON map before touching SQLite.
  static BackupPayload parseBackupPayload(Map<String, dynamic> data) {
    final rawCustomers = data['customers'];
    final rawTransactions = data['transactions'];

    if (rawCustomers is! List || rawTransactions is! List) {
      throw const FormatException('Backup JSON must contain customers and transactions lists.');
    }

    final customers = <Customer>[];
    final customerIds = <int>{};
    for (final item in rawCustomers) {
      if (item is! Map) {
        throw const FormatException('Invalid customer entry in backup.');
      }
      final map = Map<String, dynamic>.from(item);
      final name = (map['name'] as String?)?.trim() ?? '';
      if (name.isEmpty) {
        throw const FormatException('Customer entry is missing a name.');
      }
      final customer = Customer.fromMap(map);
      customers.add(customer);
      if (customer.id != null) {
        customerIds.add(customer.id!);
      }
    }

    final transactions = <TransactionRecord>[];
    for (final item in rawTransactions) {
      if (item is! Map) {
        throw const FormatException('Invalid transaction entry in backup.');
      }
      final map = Map<String, dynamic>.from(item);
      final tx = TransactionRecord.fromMap(map);
      if (tx.type != 'credit' && tx.type != 'payment') {
        throw FormatException('Unsupported transaction type: ${tx.type}');
      }
      if (tx.amount <= 0) {
        throw const FormatException('Transaction amount must be positive.');
      }
      if (customerIds.isNotEmpty && !customerIds.contains(tx.customerId)) {
        throw FormatException('Transaction references unknown customer ID ${tx.customerId}.');
      }
      transactions.add(tx);
    }

    return BackupPayload(customers: customers, transactions: transactions);
  }

  /// Atomically replaces the local ledger with a validated backup payload.
  Future<BackupPayload> restoreFromBackupMap(Map<String, dynamic> data) async {
    if (kIsWeb) return _webStore.restoreFromBackupMap(data);
    final payload = parseBackupPayload(data);
    final db = await instance.database;

    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('customers');

      for (final customer in payload.customers) {
        final map = customer.toMap();
        if (customer.id == null) {
          map.remove('id');
        }
        await txn.insert('customers', map);
      }

      for (final tx in payload.transactions) {
        final map = tx.toMap();
        if (tx.id == null) {
          map.remove('id');
        }
        await txn.insert('transactions', map);
      }
    });

    return payload;
  }

  /// Delete all data for fresh reset
  Future<void> resetDatabase() async {
    if (kIsWeb) return _webStore.resetDatabase();
    final db = await instance.database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('customers');
    });
  }

  /// Get all transactions for a specific customer
  Future<List<TransactionRecord>> getCustomerTransactions(int customerId) async {
    if (kIsWeb) return _webStore.getCustomerTransactions(customerId);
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
    if (kIsWeb) return _webStore.getCustomerById(customerId);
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
