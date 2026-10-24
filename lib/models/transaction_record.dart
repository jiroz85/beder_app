/// Transaction Record Model (የብድር እና ክፍያ እንቅስቃሴ)
class TransactionRecord {
  final int? id;
  final int customerId;
  final String customerName;
  final String type; // 'credit' (ብድር) or 'payment' (ክፍያ)
  final double amount;
  final String? note; // e.g. "ዘይት እና ስኳር" or "በቴሌብር የተከፈለ"
  final String paymentMethod; // 'cash', 'telebirr', 'cbe_birr', 'other'
  final DateTime createdAt;

  TransactionRecord({
    this.id,
    required this.customerId,
    required this.customerName,
    required this.type,
    required this.amount,
    this.note,
    this.paymentMethod = 'cash',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'customer_id': customerId,
      'customer_name': customerName,
      'type': type,
      'amount': amount,
      'note': note,
      'payment_method': paymentMethod,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory TransactionRecord.fromMap(Map<String, dynamic> map) {
    return TransactionRecord(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int,
      customerName: map['customer_name'] as String,
      type: map['type'] as String,
      amount: (map['amount'] as num).toDouble(),
      note: map['note'] as String?,
      paymentMethod: (map['payment_method'] as String?) ?? 'cash',
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
