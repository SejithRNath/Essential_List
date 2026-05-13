class InventoryItem {
  final String id;
  final String name;
  final String? quantity;
  final String addedBy;
  final DateTime addedAt;
  final bool isShopping;

  InventoryItem({
    required this.id,
    required this.name,
    this.quantity,
    required this.addedBy,
    required this.addedAt,
    this.isShopping = false,
  });

  InventoryItem copyWith({
    String? id,
    String? name,
    String? quantity,
    String? addedBy,
    DateTime? addedAt,
    bool? isShopping,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      name: name ?? this.name,
      quantity: quantity ?? this.quantity,
      addedBy: addedBy ?? this.addedBy,
      addedAt: addedAt ?? this.addedAt,
      isShopping: isShopping ?? this.isShopping,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'quantity': quantity,
      'addedBy': addedBy,
      'addedAt': addedAt.toIso8601String(),
      'isShopping': isShopping,
    };
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json, String id) {
    return InventoryItem(
      id: id,
      name: json['name'] as String,
      quantity: json['quantity'] as String?,
      addedBy: json['addedBy'] as String,
      addedAt: DateTime.parse(json['addedAt'] as String),
      isShopping: json['isShopping'] as bool? ?? false,
    );
  }
}
