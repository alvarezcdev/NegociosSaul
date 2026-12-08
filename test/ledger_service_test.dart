import 'package:caja_negocio/data/ledger_store.dart';
import 'package:caja_negocio/models/cash_movement.dart';
import 'package:caja_negocio/models/debtor.dart';
import 'package:caja_negocio/models/product.dart';
import 'package:caja_negocio/services/ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryLedgerStore implements LedgerStore {
  int _nextProductId = 1;
  int _nextMovementId = 1;
  int _nextDebtorId = 1;
  int _nextPaymentId = 1;

  final List<Product> _products = <Product>[];
  final List<CashMovement> _movements = <CashMovement>[];
  final List<Debtor> _debtors = <Debtor>[];
  final List<DebtPayment> _payments = <DebtPayment>[];

  @override
  Future<List<Product>> getProducts({bool includeInactive = true}) async {
    return _products
        .where((Product p) => includeInactive || p.active)
        .toList();
  }

  @override
  Future<Product> insertProduct(Product product) async {
    final Product saved = product.copyWith(id: _nextProductId++);
    _products.add(saved);
    return saved;
  }

  @override
  Future<void> updateProduct(Product product) async {
    final int idx = _products.indexWhere((Product p) => p.id == product.id);
    if (idx != -1) _products[idx] = product;
  }

  @override
  Future<List<CashMovement>> getCashMovements() async {
    return List<CashMovement>.from(_movements.reversed);
  }

  @override
  Future<CashMovement> insertCashMovement(CashMovement movement) async {
    final CashMovement saved = movement.copyWith(id: _nextMovementId++);
    _movements.add(saved);
    return saved;
  }

  @override
  Future<List<Debtor>> getDebtors() async {
    return _debtors.map(_hydrateDebtor).toList();
  }

  @override
  Future<Debtor?> getDebtorById(int id) async {
    final int idx = _debtors.indexWhere((Debtor d) => d.id == id);
    if (idx == -1) return null;
    return _hydrateDebtor(_debtors[idx]);
  }

  @override
  Future<Debtor> insertDebtor(Debtor debtor) async {
    final Debtor saved = debtor.copyWith(id: _nextDebtorId++);
    _debtors.add(saved);
    return saved;
  }

  @override
  Future<List<DebtPayment>> getPaymentsForDebtor(int debtorId) async {
    return _payments.where((DebtPayment p) => p.debtorId == debtorId).toList();
  }

  @override
  Future<void> applyDebtPaymentAtomic({
    required Debtor debtor,
    required DebtPayment payment,
    required CashMovement cashIncome,
    required bool markAsPaid,
  }) async {
    _payments.add(
      DebtPayment(
        id: _nextPaymentId++,
        debtorId: payment.debtorId,
        amountCop: payment.amountCop,
        note: payment.note,
        paidAt: payment.paidAt,
      ),
    );
    _movements.add(cashIncome.copyWith(id: _nextMovementId++));
    if (markAsPaid) {
      final int idx = _debtors.indexWhere((Debtor d) => d.id == debtor.id);
      if (idx != -1) {
        _debtors[idx] = _debtors[idx].copyWith(paidAt: payment.paidAt);
      }
    }
  }

  @override
  Future<void> undoLastPaymentAtomic(int debtorId) async {
    final int lastPaymentIdx =
        _payments.lastIndexWhere((DebtPayment p) => p.debtorId == debtorId);
    if (lastPaymentIdx != -1) {
      final DebtPayment removed = _payments.removeAt(lastPaymentIdx);
      final int movIdx = _movements.lastIndexWhere(
        (CashMovement m) =>
            m.debtorId == debtorId &&
            m.type == CashMovementType.debtPayment &&
            m.amountCop == removed.amountCop &&
            m.occurredAt == removed.paidAt,
      );
      if (movIdx != -1) {
        _movements.removeAt(movIdx);
      }
    }
    final int debtorIdx = _debtors.indexWhere((Debtor d) => d.id == debtorId);
    if (debtorIdx != -1) {
      _debtors[debtorIdx] = _debtors[debtorIdx].copyWith(clearPaidAt: true);
    }
  }

  Debtor _hydrateDebtor(Debtor base) {
    final int paidSum = _payments
        .where((DebtPayment p) => p.debtorId == base.id)
        .fold<int>(0, (int sum, DebtPayment p) => sum + p.amountCop);
    return base.copyWith(paidAmountCop: paidSum);
  }
}

void main() {
  late _InMemoryLedgerStore store;
  late LedgerService service;

  setUp(() {
    store = _InMemoryLedgerStore();
    service = LedgerService(store);
  });

  test('flujo de caja calcula base + ventas + cobros - gastos por día', () async {
    final DateTime hoy = DateTime(2026, 12, 8, 9, 0);
    final DateTime ayer = DateTime(2026, 12, 7, 15, 0);

    final Product arroz = await service.addProduct(
      name: 'Arroz Diana 500g',
      category: 'Abarrotes',
      salePriceCop: 2800,
      costCop: 2200,
      now: hoy,
    );
    expect(arroz.unitProfitCop, 600);

    await service.recordCashOpening(amountCop: 50000, now: hoy);
    await service.recordProductSale(product: arroz, quantity: 3, now: hoy); // +8.400
    await service.recordExpense(
      amountCop: 4000,
      description: 'Bolsas plásticas',
      now: hoy,
    );
    await service.recordSale(amountCop: 20000, description: 'Venta ayer', now: ayer);

    final List<CashMovement> movements = await service.listMovements();
    final CashFlowSummary summaryHoy = service.computeSummary(movements, forDay: hoy);

    expect(summaryHoy.openingCop, 50000);
    expect(summaryHoy.salesCop, 8400);
    expect(summaryHoy.expensesCop, 4000);
    expect(summaryHoy.netBalanceCop, 54400);
  });

  test('clasifica morosos, aplica abonos parciales, tacha pagados y permite deshacer', () async {
    final DateTime hoy = DateTime(2026, 12, 8, 10, 0);

    final Debtor moroso = await service.addDebtor(
      customerName: 'Carlos Pérez',
      concept: 'Mercado fiado',
      amountCop: 30000,
      dueDate: DateTime(2026, 12, 3),
      now: hoy,
    );
    final Debtor alDia = await service.addDebtor(
      customerName: 'Marta Gómez',
      concept: 'Huevos x30',
      amountCop: 18000,
      dueDate: DateTime(2026, 12, 15),
      now: hoy,
    );

    // Ordenamiento: morosos primero.
    final List<Debtor> sorted = await service.listSortedDebtors(now: hoy);
    expect(sorted.first.id, moroso.id);
    expect(sorted.first.status(hoy), DebtorStatus.moroso);
    expect(sorted.first.daysOverdue(hoy), 5);
    expect(sorted.last.id, alDia.id);

    // Abono parcial de $10.000 a Carlos -> saldo $20.000 y suma a caja.
    await service.recordDebtPayment(
      debtorId: moroso.id!,
      amountCop: 10000,
      note: 'Abono efectivo',
      now: hoy,
    );
    Debtor? carlosActualizado = await store.getDebtorById(moroso.id!);
    expect(carlosActualizado!.remainingCop, 20000);
    expect(carlosActualizado.isPaid, isFalse);

    // Abono mayor al saldo debe fallar.
    expect(
      () => service.recordDebtPayment(
        debtorId: moroso.id!,
        amountCop: 25000,
        now: hoy,
      ),
      throwsArgumentError,
    );

    // Tachar a Carlos como pagado -> liquida los $20.000 restantes y suma a caja.
    await service.markDebtorAsPaid(debtorId: moroso.id!, now: hoy);
    carlosActualizado = await store.getDebtorById(moroso.id!);
    expect(carlosActualizado!.isPaid, isTrue);
    expect(carlosActualizado.remainingCop, 0);

    CashFlowSummary summary = service.computeSummary(await service.listMovements(), forDay: hoy);
    expect(summary.debtCollectionsCop, 30000);

    // Deshacer el tachado -> revierte los $20.000 en deuda y caja.
    await service.undoLastPayment(moroso.id!);
    carlosActualizado = await store.getDebtorById(moroso.id!);
    expect(carlosActualizado!.isPaid, isFalse);
    expect(carlosActualizado.remainingCop, 20000);

    summary = service.computeSummary(await service.listMovements(), forDay: hoy);
    expect(summary.debtCollectionsCop, 10000);
  });
}
