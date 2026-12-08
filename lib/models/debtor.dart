/// Estado de cobranza de un cliente con deuda.
enum DebtorStatus {
  moroso('Moroso', 0),
  porVencer('Por vencer', 1),
  alDia('Al día', 2),
  pagado('Pagado', 3);

  const DebtorStatus(this.label, this.sortPriority);

  final String label;
  final int sortPriority;
}

/// Registro de abono parcial o pago total realizado por un deudor.
class DebtPayment {
  const DebtPayment({
    this.id,
    required this.debtorId,
    required this.amountCop,
    this.note = '',
    required this.paidAt,
  });

  final int? id;
  final int debtorId;
  final int amountCop;
  final String note;
  final DateTime paidAt;

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'debtor_id': debtorId,
      'amount_cop': amountCop,
      'note': note,
      'paid_at': paidAt.toIso8601String(),
    };
  }

  factory DebtPayment.fromMap(Map<String, Object?> map) {
    return DebtPayment(
      id: map['id'] as int?,
      debtorId: map['debtor_id'] as int,
      amountCop: map['amount_cop'] as int,
      note: (map['note'] as String?) ?? '',
      paidAt: DateTime.parse(map['paid_at'] as String),
    );
  }
}

/// Cliente con cuenta por cobrar ("fiado").
class Debtor {
  const Debtor({
    this.id,
    required this.customerName,
    this.phone = '',
    required this.concept,
    required this.originalAmountCop,
    this.paidAmountCop = 0,
    this.dueDate,
    this.paidAt,
    required this.createdAt,
  });

  final int? id;
  final String customerName;
  final String phone;
  final String concept;
  final int originalAmountCop;
  final int paidAmountCop;
  final DateTime? dueDate;
  final DateTime? paidAt;
  final DateTime createdAt;

  /// Saldo pendiente en COP (nunca menor que 0).
  int get remainingCop {
    if (paidAt != null) return 0;
    final int diff = originalAmountCop - paidAmountCop;
    return diff > 0 ? diff : 0;
  }

  /// Indica si la deuda ya fue saldada/tachada.
  bool get isPaid => paidAt != null || paidAmountCop >= originalAmountCop;

  /// Días de atraso respecto a la fecha límite (0 si no está vencida o ya pagó).
  int daysOverdue(DateTime now) {
    if (isPaid || dueDate == null) return 0;
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final int diff = today.difference(dueDay).inDays;
    return diff > 0 ? diff : 0;
  }

  /// Clasifica al deudor en `moroso`, `porVencer`, `alDia` o `pagado`.
  DebtorStatus status(DateTime now) {
    if (isPaid) return DebtorStatus.pagado;
    if (dueDate == null) return DebtorStatus.alDia;

    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime dueDay = DateTime(dueDate!.year, dueDate!.month, dueDate!.day);
    final int daysUntilDue = dueDay.difference(today).inDays;

    if (daysUntilDue < 0) return DebtorStatus.moroso;
    if (daysUntilDue <= 2) return DebtorStatus.porVencer;
    return DebtorStatus.alDia;
  }

  Debtor copyWith({
    int? id,
    String? customerName,
    String? phone,
    String? concept,
    int? originalAmountCop,
    int? paidAmountCop,
    DateTime? dueDate,
    bool clearDueDate = false,
    DateTime? paidAt,
    bool clearPaidAt = false,
    DateTime? createdAt,
  }) {
    return Debtor(
      id: id ?? this.id,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      concept: concept ?? this.concept,
      originalAmountCop: originalAmountCop ?? this.originalAmountCop,
      paidAmountCop: paidAmountCop ?? this.paidAmountCop,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      paidAt: clearPaidAt ? null : (paidAt ?? this.paidAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'customer_name': customerName,
      'phone': phone,
      'concept': concept,
      'original_amount_cop': originalAmountCop,
      'paid_at': paidAt?.toIso8601String(),
      'due_date': dueDate?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory Debtor.fromMap(Map<String, Object?> map, {int paidAmountCop = 0}) {
    return Debtor(
      id: map['id'] as int?,
      customerName: map['customer_name'] as String,
      phone: (map['phone'] as String?) ?? '',
      concept: map['concept'] as String,
      originalAmountCop: map['original_amount_cop'] as int,
      paidAmountCop: paidAmountCop,
      dueDate: map['due_date'] != null
          ? DateTime.parse(map['due_date'] as String)
          : null,
      paidAt: map['paid_at'] != null
          ? DateTime.parse(map['paid_at'] as String)
          : null,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
