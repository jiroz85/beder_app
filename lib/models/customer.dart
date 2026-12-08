/// Customer Model for Beder (የደንበኛ መረጃ)
class Customer {
  final int? id;
  final String name;
  final String? phone;
  final String? nickname; // e.g. "አበበ ባለታክሲው"
  final double currentBalance; // Positive = owes money (ባለዕዳ)
  final bool isArchived;
  final DateTime? lastRemindedAt;
  final DateTime createdAt;

  Customer({
    this.id,
    required this.name,
    this.phone,
    this.nickname,
    this.currentBalance = 0.0,
    this.isArchived = false,
    this.lastRemindedAt,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'nickname': nickname,
      'current_balance': currentBalance,
      'is_archived': isArchived ? 1 : 0,
      'last_reminded_at': lastRemindedAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Customer.fromMap(Map<String, dynamic> map) {
    final rawArchived = map['is_archived'];
    final archived = rawArchived is bool
        ? rawArchived
        : ((rawArchived as num?)?.toInt() ?? 0) == 1;
    final rawReminded = map['last_reminded_at'] as String?;

    return Customer(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      nickname: map['nickname'] as String?,
      currentBalance: (map['current_balance'] as num).toDouble(),
      isArchived: archived,
      lastRemindedAt:
          rawReminded != null && rawReminded.isNotEmpty ? DateTime.parse(rawReminded) : null,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Customer && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
