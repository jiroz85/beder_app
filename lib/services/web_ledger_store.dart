import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/customer.dart';
import '../models/transaction_record.dart';
import 'database_helper.dart';

/// Lightweight SharedPreferences-backed ledger used ONLY when running on Web (Chrome),
/// keeping the Android SQLite path untouched and zero extra packages required.
class WebLedgerStore {
  static const String _customersKey = 'web_ledger_customers';
  static const String _transactionsKey = 'web_ledger_transactions';
  static const String _nextCustomerIdKey = 'web_ledger_next_cust_id';
  static const String _nextTxIdKey = 'web_ledger_next_tx_id';

  Future<List<Customer>> _loadCustomers() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_customersKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => Customer.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _saveCustomers(List<Customer> customers) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _customersKey,
      jsonEncode(customers.map((c) => c.toMap()).toList()),
    );
  }

  Future<List<TransactionRecord>> _loadTransactions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_transactionsKey);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => TransactionRecord.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _saveTransactions(List<TransactionRecord> txns) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _transactionsKey,
      jsonEncode(txns.map((t) => t.toMap()).toList()),
    );
  }

  Future<int> _allocateId(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final next = prefs.getInt(key) ?? 1;
    await prefs.setInt(key, next + 1);
    return next;
  }

  Set<int> _reversedIds(List<TransactionRecord> txns) {
    return txns
        .where((t) => t.reversedTxId != null)
        .map((t) => t.reversedTxId!)
        .toSet();
  }

  bool _isUnreversed(TransactionRecord tx, Set<int> reversedIds) {
    return !tx.isReversal && (tx.id == null || !reversedIds.contains(tx.id));
  }

  Future<Map<String, dynamic>> getDashboardMetrics() async {
    final customers = await _loadCustomers();
    final txns = await _loadTransactions();
    final revIds = _reversedIds(txns);
    final todayStr = DateTime.now().toIso8601String().substring(0, 10);

    double totalDebt = 0.0;
    int debtorsCount = 0;
    for (final c in customers) {
      if (c.currentBalance > 0) {
        totalDebt += c.currentBalance;
        debtorsCount++;
      }
    }

    double todayCollected = 0.0;
    double todayCredit = 0.0;
    for (final tx in txns) {
      if (tx.createdAt.toIso8601String().startsWith(todayStr) &&
          _isUnreversed(tx, revIds)) {
        if (tx.type == 'payment') todayCollected += tx.amount;
        if (tx.type == 'credit') todayCredit += tx.amount;
      }
    }

    final sorted = List<TransactionRecord>.from(txns)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return {
      'totalDebt': totalDebt,
      'debtorsCount': debtorsCount,
      'todayCollected': todayCollected,
      'todayCredit': todayCredit,
      'recentTransactions': sorted.take(8).toList(),
    };
  }

  Future<double> getTotalOutstandingDebt() async {
    final customers = await _loadCustomers();
    return customers
        .where((c) => c.currentBalance > 0)
        .fold<double>(0.0, (sum, c) => sum + c.currentBalance);
  }

  Future<double> getTodayCollected() async {
    final metrics = await getDashboardMetrics();
    return metrics['todayCollected'] as double;
  }

  Future<double> getTodayCreditGiven() async {
    final metrics = await getDashboardMetrics();
    return metrics['todayCredit'] as double;
  }

  Future<int> getActiveDebtorsCount() async {
    final customers = await _loadCustomers();
    return customers.where((c) => c.currentBalance > 0).length;
  }

  Future<int> getTransactionCount() async {
    final txns = await _loadTransactions();
    return txns.length;
  }

  Future<List<TransactionRecord>> getRecentTransactions({int limit = 10}) async {
    final txns = await _loadTransactions()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return txns.take(limit).toList();
  }

  Future<List<TransactionRecord>> getAllTransactions() async {
    final txns = await _loadTransactions()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return txns;
  }

  Future<List<Customer>> getAllCustomers({bool includeArchived = false}) async {
    final customers = await _loadCustomers();
    final filtered = includeArchived
        ? customers
        : customers.where((c) => !c.isArchived).toList();
    filtered.sort((a, b) {
      final cmp = b.currentBalance.compareTo(a.currentBalance);
      return cmp != 0 ? cmp : a.name.compareTo(b.name);
    });
    return filtered;
  }

  Future<Map<int, DateTime>> getCustomerLastActivityMap() async {
    final txns = await _loadTransactions();
    final map = <int, DateTime>{};
    for (final tx in txns) {
      final existing = map[tx.customerId];
      if (existing == null || tx.createdAt.isAfter(existing)) {
        map[tx.customerId] = tx.createdAt;
      }
    }
    return map;
  }

  Future<void> setCustomerArchived(int customerId, bool archived) async {
    final customers = await _loadCustomers();
    final idx = customers.indexWhere((c) => c.id == customerId);
    if (idx == -1) return;
    final c = customers[idx];
    customers[idx] = Customer(
      id: c.id,
      name: c.name,
      phone: c.phone,
      nickname: c.nickname,
      currentBalance: c.currentBalance,
      isArchived: archived,
      lastRemindedAt: c.lastRemindedAt,
      createdAt: c.createdAt,
    );
    await _saveCustomers(customers);
  }

  Future<void> recordCustomerReminder(int customerId) async {
    final customers = await _loadCustomers();
    final idx = customers.indexWhere((c) => c.id == customerId);
    if (idx == -1) return;
    final c = customers[idx];
    customers[idx] = Customer(
      id: c.id,
      name: c.name,
      phone: c.phone,
      nickname: c.nickname,
      currentBalance: c.currentBalance,
      isArchived: c.isArchived,
      lastRemindedAt: DateTime.now(),
      createdAt: c.createdAt,
    );
    await _saveCustomers(customers);
  }

  Future<CustomerLedgerSummary> getCustomerLedgerSummary(int customerId) async {
    final txns = await _loadTransactions();
    final revIds = _reversedIds(txns);
    double totalCredit = 0.0;
    double totalRepaid = 0.0;

    for (final tx in txns) {
      if (tx.customerId == customerId && _isUnreversed(tx, revIds)) {
        if (tx.type == 'credit') totalCredit += tx.amount;
        if (tx.type == 'payment') totalRepaid += tx.amount;
      }
    }
    return CustomerLedgerSummary(
      totalCredit: totalCredit,
      totalRepaid: totalRepaid,
    );
  }

  Future<List<Customer>> getHighRiskCustomers() async {
    final customers = await _loadCustomers();
    final txns = await _loadTransactions();
    final cutoff = DateTime.now().subtract(const Duration(days: 30));

    final result = customers.where((c) {
      if (c.isArchived || c.currentBalance <= 0) return false;
      final hasRecentTx = txns.any(
        (t) => t.customerId == c.id && t.createdAt.isAfter(cutoff),
      );
      return !hasRecentTx;
    }).toList();

    result.sort((a, b) => b.currentBalance.compareTo(a.currentBalance));
    return result;
  }

  Future<int> addCustomer({
    required String name,
    String? phone,
    String? nickname,
    double initialDebt = 0.0,
  }) async {
    final customers = await _loadCustomers();
    final customerId = await _allocateId(_nextCustomerIdKey);
    final now = DateTime.now();

    customers.add(Customer(
      id: customerId,
      name: name,
      phone: phone,
      nickname: nickname,
      currentBalance: initialDebt,
      createdAt: now,
    ));
    await _saveCustomers(customers);

    if (initialDebt > 0) {
      final txns = await _loadTransactions();
      final txId = await _allocateId(_nextTxIdKey);
      txns.add(TransactionRecord(
        id: txId,
        customerId: customerId,
        customerName: name,
        type: 'credit',
        amount: initialDebt,
        note: 'Initial Debt / Liqii Duraanii',
        paymentMethod: 'cash',
        createdAt: now,
      ));
      await _saveTransactions(txns);
    }

    return customerId;
  }

  Future<int> deleteCustomer(int id) async {
    final customers = await _loadCustomers();
    final before = customers.length;
    customers.removeWhere((c) => c.id == id);
    await _saveCustomers(customers);

    final txns = await _loadTransactions();
    txns.removeWhere((t) => t.customerId == id);
    await _saveTransactions(txns);

    return before - customers.length;
  }

  Future<int> _addTransaction({
    required int customerId,
    required String customerName,
    required String type,
    required double amount,
    String? note,
    required String paymentMethod,
    int? reversedTxId,
    required double balanceDelta,
  }) async {
    final customers = await _loadCustomers();
    final idx = customers.indexWhere((c) => c.id == customerId);
    if (idx != -1) {
      final c = customers[idx];
      customers[idx] = Customer(
        id: c.id,
        name: c.name,
        phone: c.phone,
        nickname: c.nickname,
        currentBalance: c.currentBalance + balanceDelta,
        isArchived: c.isArchived,
        lastRemindedAt: c.lastRemindedAt,
        createdAt: c.createdAt,
      );
      await _saveCustomers(customers);
    }

    final txns = await _loadTransactions();
    final txId = await _allocateId(_nextTxIdKey);
    txns.add(TransactionRecord(
      id: txId,
      customerId: customerId,
      customerName: customerName,
      type: type,
      amount: amount,
      note: note,
      paymentMethod: paymentMethod,
      reversedTxId: reversedTxId,
      createdAt: DateTime.now(),
    ));
    await _saveTransactions(txns);
    return txId;
  }

  Future<int> recordCreditTransaction({
    required int customerId,
    required String customerName,
    required double amount,
    String? note,
  }) {
    return _addTransaction(
      customerId: customerId,
      customerName: customerName,
      type: 'credit',
      amount: amount,
      note: note,
      paymentMethod: 'cash',
      balanceDelta: amount,
    );
  }

  Future<int> recordPaymentTransaction({
    required int customerId,
    required String customerName,
    required double amount,
    String? note,
    String paymentMethod = 'cash',
  }) {
    return _addTransaction(
      customerId: customerId,
      customerName: customerName,
      type: 'payment',
      amount: amount,
      note: note,
      paymentMethod: paymentMethod,
      balanceDelta: -amount,
    );
  }

  Future<TransactionRecord?> findRecentDuplicatePayment({
    required int customerId,
    required double amount,
    Duration window = const Duration(seconds: 60),
  }) async {
    final txns = await _loadTransactions();
    final revIds = _reversedIds(txns);
    final cutoff = DateTime.now().subtract(window);

    final matches = txns.where((tx) {
      return tx.customerId == customerId &&
          tx.type == 'payment' &&
          !tx.createdAt.isBefore(cutoff) &&
          _isUnreversed(tx, revIds) &&
          (tx.amount - amount).abs() < 0.001;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return matches.isNotEmpty ? matches.first : null;
  }

  Future<int> reverseTransaction(
    TransactionRecord original, {
    String? reason,
  }) async {
    if (original.id == null) {
      throw ArgumentError('Cannot reverse a transaction without an ID.');
    }
    if (original.isReversal) {
      throw StateError('Cannot reverse a reversal transaction.');
    }

    final txns = await _loadTransactions();
    if (txns.any((t) => t.reversedTxId == original.id)) {
      throw StateError('Transaction has already been reversed.');
    }

    final isCredit = original.type == 'credit';
    final cleanReason = reason?.trim();
    return _addTransaction(
      customerId: original.customerId,
      customerName: original.customerName,
      type: isCredit ? 'payment' : 'credit',
      amount: original.amount,
      note: (cleanReason != null && cleanReason.isNotEmpty)
          ? cleanReason
          : 'Reversal / Correction',
      paymentMethod: original.paymentMethod,
      reversedTxId: original.id,
      balanceDelta: isCredit ? -original.amount : original.amount,
    );
  }

  Future<BackupPayload> restoreFromBackupMap(Map<String, dynamic> data) async {
    final payload = DatabaseHelper.parseBackupPayload(data);
    await _saveCustomers(payload.customers);
    await _saveTransactions(payload.transactions);

    final maxCustomerId = payload.customers.fold<int>(
      0,
      (maxId, c) => (c.id != null && c.id! > maxId) ? c.id! : maxId,
    );
    final maxTxId = payload.transactions.fold<int>(
      0,
      (maxId, t) => (t.id != null && t.id! > maxId) ? t.id! : maxId,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_nextCustomerIdKey, maxCustomerId + 1);
    await prefs.setInt(_nextTxIdKey, maxTxId + 1);

    return payload;
  }

  Future<void> resetDatabase() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_customersKey);
    await prefs.remove(_transactionsKey);
    await prefs.remove(_nextCustomerIdKey);
    await prefs.remove(_nextTxIdKey);
  }

  Future<List<TransactionRecord>> getCustomerTransactions(int customerId) async {
    final txns = await _loadTransactions();
    final filtered = txns.where((t) => t.customerId == customerId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return filtered;
  }

  Future<Customer?> getCustomerById(int customerId) async {
    final customers = await _loadCustomers();
    for (final c in customers) {
      if (c.id == customerId) return c;
    }
    return null;
  }
}
