import 'dart:convert';

import '../core/money_cop.dart';
import '../data/ledger_store.dart';
import '../models/cash_movement.dart';
import '../models/debtor.dart';
import '../models/product.dart';

/// Resumen calculado del flujo de caja para una fecha o acumulado.
class CashFlowSummary {
  const CashFlowSummary({
    required this.openingCop,
    required this.salesCop,
    required this.debtCollectionsCop,
    required this.expensesCop,
  });

  final int openingCop;
  final int salesCop;
  final int debtCollectionsCop;
  final int expensesCop;

  int get totalIncomeCop => openingCop + salesCop + debtCollectionsCop;
  int get netBalanceCop => totalIncomeCop - expensesCop;
  int get operationalProfitCop => (salesCop + debtCollectionsCop) - expensesCop;
}

/// Servicio principal de negocio: valida reglas contables y coordina caja, catálogo y deudores.
class LedgerService {
  LedgerService(this._store);

  final LedgerStore _store;

  Future<List<Product>> listProducts({bool includeInactive = true}) {
    return _store.getProducts(includeInactive: includeInactive);
  }

  Future<Product> addProduct({
    required String name,
    required String category,
    required int salePriceCop,
    int costCop = 0,
    DateTime? now,
  }) async {
    final String cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('El nombre del producto es obligatorio.');
    }
    if (salePriceCop <= 0) {
      throw ArgumentError('El precio de venta debe ser mayor a \$ 0.');
    }
    if (costCop < 0) {
      throw ArgumentError('El costo no puede ser negativo.');
    }
    return _store.insertProduct(
      Product(
        name: cleanName,
        category: category.trim().isEmpty ? 'General' : category.trim(),
        salePriceCop: salePriceCop,
        costCop: costCop,
        active: true,
        createdAt: now ?? DateTime.now(),
      ),
    );
  }

  Future<void> updateProduct(Product product) async {
    if (product.name.trim().isEmpty) {
      throw ArgumentError('El nombre del producto es obligatorio.');
    }
    if (product.salePriceCop <= 0) {
      throw ArgumentError('El precio de venta debe ser mayor a \$ 0.');
    }
    await _store.updateProduct(product.copyWith(name: product.name.trim()));
  }

  Future<void> toggleProductActive(Product product) {
    return _store.updateProduct(product.copyWith(active: !product.active));
  }

  Future<List<CashMovement>> listMovements() {
    return _store.getCashMovements();
  }

  Future<CashMovement> recordCashOpening({
    required int amountCop,
    DateTime? now,
  }) {
    if (amountCop < 0) {
      throw ArgumentError('La base inicial de caja no puede ser negativa.');
    }
    return _store.insertCashMovement(
      CashMovement(
        type: CashMovementType.opening,
        amountCop: amountCop,
        description: 'Base inicial de caja',
        occurredAt: now ?? DateTime.now(),
      ),
    );
  }

  Future<CashMovement> recordSale({
    required int amountCop,
    required String description,
    int? productId,
    DateTime? now,
  }) {
    if (amountCop <= 0) {
      throw ArgumentError('El valor de la venta debe ser mayor a \$ 0.');
    }
    final String cleanDesc = description.trim().isEmpty ? 'Venta en mostrador' : description.trim();
    return _store.insertCashMovement(
      CashMovement(
        type: CashMovementType.sale,
        amountCop: amountCop,
        description: cleanDesc,
        productId: productId,
        occurredAt: now ?? DateTime.now(),
      ),
    );
  }

  Future<CashMovement> recordProductSale({
    required Product product,
    int quantity = 1,
    DateTime? now,
  }) {
    if (quantity <= 0) {
      throw ArgumentError('La cantidad debe ser al menos 1.');
    }
    final int totalCop = product.salePriceCop * quantity;
    final String desc = quantity == 1 ? product.name : '$quantity x ${product.name}';
    return recordSale(
      amountCop: totalCop,
      description: desc,
      productId: product.id,
      now: now,
    );
  }

  Future<CashMovement> recordExpense({
    required int amountCop,
    required String description,
    DateTime? now,
  }) {
    if (amountCop <= 0) {
      throw ArgumentError('El valor del gasto debe ser mayor a \$ 0.');
    }
    final String cleanDesc = description.trim();
    if (cleanDesc.isEmpty) {
      throw ArgumentError('Indica en qué se gastó el dinero.');
    }
    return _store.insertCashMovement(
      CashMovement(
        type: CashMovementType.expense,
        amountCop: amountCop,
        description: cleanDesc,
        occurredAt: now ?? DateTime.now(),
      ),
    );
  }

  Future<Debtor> addDebtor({
    required String customerName,
    String phone = '',
    required String concept,
    required int amountCop,
    DateTime? dueDate,
    DateTime? now,
  }) {
    final String cleanCustomer = customerName.trim();
    if (cleanCustomer.isEmpty) {
      throw ArgumentError('El nombre del cliente es obligatorio.');
    }
    if (amountCop <= 0) {
      throw ArgumentError('El monto fiado debe ser mayor a \$ 0.');
    }
    final String cleanConcept = concept.trim().isEmpty ? 'Fiado en tienda' : concept.trim();
    return _store.insertDebtor(
      Debtor(
        customerName: cleanCustomer,
        phone: phone.trim(),
        concept: cleanConcept,
        originalAmountCop: amountCop,
        dueDate: dueDate,
        createdAt: now ?? DateTime.now(),
      ),
    );
  }

  /// Registra un abono parcial o total, actualizando caja automáticamente.
  Future<void> recordDebtPayment({
    required int debtorId,
    required int amountCop,
    String note = '',
    DateTime? now,
  }) async {
    if (amountCop <= 0) {
      throw ArgumentError('El abono debe ser mayor a \$ 0.');
    }
    final Debtor? debtor = await _store.getDebtorById(debtorId);
    if (debtor == null) {
      throw StateError('No se encontró el deudor.');
    }
    if (debtor.isPaid || debtor.remainingCop == 0) {
      throw StateError('Esta deuda ya fue pagada.');
    }
    if (amountCop > debtor.remainingCop) {
      throw ArgumentError(
        'El abono (${MoneyCop.format(amountCop)}) supera el saldo pendiente (${MoneyCop.format(debtor.remainingCop)}).',
      );
    }

    final DateTime timestamp = now ?? DateTime.now();
    final bool settlesDebt = amountCop == debtor.remainingCop;

    await _store.applyDebtPaymentAtomic(
      debtor: debtor,
      payment: DebtPayment(
        debtorId: debtorId,
        amountCop: amountCop,
        note: note.trim(),
        paidAt: timestamp,
      ),
      cashIncome: CashMovement(
        type: CashMovementType.debtPayment,
        amountCop: amountCop,
        description: settlesDebt
            ? 'Pago total deuda: ${debtor.customerName}'
            : 'Abono deuda: ${debtor.customerName}',
        debtorId: debtorId,
        occurredAt: timestamp,
      ),
      markAsPaid: settlesDebt,
    );
  }

  /// Tacha a quien ya pagó liquidando el saldo pendiente completo e ingresándolo a caja.
  Future<void> markDebtorAsPaid({
    required int debtorId,
    DateTime? now,
  }) async {
    final Debtor? debtor = await _store.getDebtorById(debtorId);
    if (debtor == null) {
      throw StateError('No se encontró el deudor.');
    }
    if (debtor.isPaid || debtor.remainingCop == 0) {
      return;
    }
    await recordDebtPayment(
      debtorId: debtorId,
      amountCop: debtor.remainingCop,
      note: 'Tachado como pagado',
      now: now,
    );
  }

  /// Permite deshacer un tachado/pago equivocado devolviendo la deuda a activa y ajustando la caja.
  Future<void> undoLastPayment(int debtorId) {
    return _store.undoLastPaymentAtomic(debtorId);
  }

  Future<List<DebtPayment>> listPaymentsForDebtor(int debtorId) {
    return _store.getPaymentsForDebtor(debtorId);
  }

  /// Retorna los deudores ordenados: morosos -> por vencer -> al día -> pagados (tachados).
  Future<List<Debtor>> listSortedDebtors({DateTime? now}) async {
    final DateTime reference = now ?? DateTime.now();
    final List<Debtor> debtors = await _store.getDebtors();
    debtors.sort((Debtor a, Debtor b) {
      final int priorityCompare =
          a.status(reference).sortPriority.compareTo(b.status(reference).sortPriority);
      if (priorityCompare != 0) return priorityCompare;
      if (!a.isPaid && !b.isPaid) {
        final int overdueCompare = b.daysOverdue(reference).compareTo(a.daysOverdue(reference));
        if (overdueCompare != 0) return overdueCompare;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return debtors;
  }

  /// Calcula el resumen de caja filtrando opcionalmente por un día específico.
  CashFlowSummary computeSummary(List<CashMovement> movements, {DateTime? forDay}) {
    int opening = 0;
    int sales = 0;
    int debtCollections = 0;
    int expenses = 0;

    for (final CashMovement m in movements) {
      if (forDay != null && !_isSameDay(m.occurredAt, forDay)) {
        continue;
      }
      switch (m.type) {
        case CashMovementType.opening:
          opening += m.amountCop;
        case CashMovementType.sale:
          sales += m.amountCop;
        case CashMovementType.debtPayment:
          debtCollections += m.amountCop;
        case CashMovementType.expense:
          expenses += m.amountCop;
      }
    }

    return CashFlowSummary(
      openingCop: opening,
      salesCop: sales,
      debtCollectionsCop: debtCollections,
      expensesCop: expenses,
    );
  }

  /// Genera un respaldo JSON completo con productos, movimientos y deudores.
  Future<String> exportBackupJson() async {
    final List<Product> products = await _store.getProducts();
    final List<CashMovement> movements = await _store.getCashMovements();
    final List<Debtor> debtors = await _store.getDebtors();

    final Map<String, Object?> payload = <String, Object?>{
      'app': 'caja_negocio',
      'currency': 'COP',
      'exported_at': DateTime.now().toIso8601String(),
      'products': products.map((Product p) => p.toMap()).toList(),
      'cash_movements': movements.map((CashMovement m) => m.toMap()).toList(),
      'debtors': debtors
          .map(
            (Debtor d) => <String, Object?>{
              ...d.toMap(),
              'paid_amount_cop': d.paidAmountCop,
              'remaining_cop': d.remainingCop,
            },
          )
          .toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
