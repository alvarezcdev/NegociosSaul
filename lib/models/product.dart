/// Producto registrado en el catálogo del negocio.
class Product {
  const Product({
    this.id,
    required this.name,
    required this.category,
    required this.salePriceCop,
    this.costCop = 0,
    this.active = true,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String category;
  final int salePriceCop;
  final int costCop;
  final bool active;
  final DateTime createdAt;

  /// Ganancia unitaria estimada en pesos colombianos.
  int get unitProfitCop => salePriceCop - costCop;

  Product copyWith({
    int? id,
    String? name,
    String? category,
    int? salePriceCop,
    int? costCop,
    bool? active,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      salePriceCop: salePriceCop ?? this.salePriceCop,
      costCop: costCop ?? this.costCop,
      active: active ?? this.active,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'category': category,
      'sale_price_cop': salePriceCop,
      'cost_cop': costCop,
      'active': active ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Product.fromMap(Map<String, Object?> map) {
    return Product(
      id: map['id'] as int?,
      name: map['name'] as String,
      category: map['category'] as String,
      salePriceCop: map['sale_price_cop'] as int,
      costCop: (map['cost_cop'] as int?) ?? 0,
      active: ((map['active'] as int?) ?? 1) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
