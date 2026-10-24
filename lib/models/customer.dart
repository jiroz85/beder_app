/// Customer Model for Beder (የደንበኛ መረጃ)
class Customer {
  final int? id;
  final String name;
  final String? phone;
  final String? nickname; // e.g. "አበበ ባለታክሲው"
  final double currentBalance; // Positive = owes money (ባለዕዳ)
  final DateTime createdAt;

  Customer({
    this.id,
    required this.name,
    this.phone,
    this.nickname,
    this.currentBalance = 0.0,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'nickname': nickname,
      'current_balance': currentBalance,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: map['id'] as int?,
      name: map['name'] as String,
      phone: map['phone'] as String?,
      nickname: map['nickname'] as String?,
      currentBalance: (map['current_balance'] as num).toDouble(),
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
