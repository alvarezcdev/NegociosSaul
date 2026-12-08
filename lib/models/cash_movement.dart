/// Tipos de movimiento en el flujo de caja del negocio.
enum CashMovementType {
  opening('opening', 'Apertura de caja', true),
  sale('sale', 'Venta', true),
  debtPayment('debt_payment', 'Abono / Pago de deuda', true),
  expense('expense', 'Gasto / Egreso', false);

  const CashMovementType(this.dbValue, this.label, this.isIncome);

  final String dbValue;
  final String label;
  final bool isIncome;

  static CashMovementType fromDb(String value) {
    return CashMovementType.values.firstWhere(
      (CashMovementType type) => type.dbValue == value,
      orElse: () => CashMovementType.sale,
    );
  }
}

/// Movimiento individual en el flujo de caja (siempre con monto positivo en COP).
class CashMovement {
  const CashMovement({
    this.id,
    required this.type,
    required this.amountCop,
    required this.description,
    this.productId,
    this.debtorId,
    required this.occurredAt,
  });

  final int? id;
  final CashMovementType type;
  final int amountCop;
  final String description;
  final int? productId;
  final int? debtorId;
  final DateTime occurredAt;

  /// Impacto con signo sobre el efectivo en caja (`+` ingreso, `-` egreso).
  int get signedAmountCop => type.isIncome ? amountCop : -amountCop;

  CashMovement copyWith({
    int? id,
    CashMovementType? type,
    int? amountCop,
    String? description,
    int? productId,
    int? debtorId,
    DateTime? occurredAt,
  }) {
    return CashMovement(
      id: id ?? this.id,
      type: type ?? this.type,
      amountCop: amountCop ?? this.amountCop,
      description: description ?? this.description,
      productId: productId ?? this.productId,
      debtorId: debtorId ?? this.debtorId,
      occurredAt: occurredAt ?? this.occurredAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'type': type.dbValue,
      'amount_cop': amountCop,
      'description': description,
      'product_id': productId,
      'debtor_id': debtorId,
      'occurred_at': occurredAt.toIso8601String(),
    };
  }

  factory CashMovement.fromMap(Map<String, Object?> map) {
    return CashMovement(
      id: map['id'] as int?,
      type: CashMovementType.fromDb(map['type'] as String),
      amountCop: map['amount_cop'] as int,
      description: map['description'] as String,
      productId: map['product_id'] as int?,
      debtorId: map['debtor_id'] as int?,
      occurredAt: DateTime.parse(map['occurred_at'] as String),
    );
  }
}
