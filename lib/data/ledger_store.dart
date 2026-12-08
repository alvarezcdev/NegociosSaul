import '../models/cash_movement.dart';
import '../models/debtor.dart';
import '../models/product.dart';

/// Contrato de persistencia desacoplado de SQLite para permitir pruebas unitarias rápidas.
abstract class LedgerStore {
  Future<List<Product>> getProducts({bool includeInactive = true});
  Future<Product> insertProduct(Product product);
  Future<void> updateProduct(Product product);

  Future<List<CashMovement>> getCashMovements();
  Future<CashMovement> insertCashMovement(CashMovement movement);

  Future<List<Debtor>> getDebtors();
  Future<Debtor?> getDebtorById(int id);
  Future<Debtor> insertDebtor(Debtor debtor);
  Future<List<DebtPayment>> getPaymentsForDebtor(int debtorId);

  /// Registra un abono, actualiza `paid_at` si salda la deuda e inserta el ingreso en caja
  /// dentro de una misma operación atómica.
  Future<void> applyDebtPaymentAtomic({
    required Debtor debtor,
    required DebtPayment payment,
    required CashMovement cashIncome,
    required bool markAsPaid,
  });

  /// Revierte el último pago/tachado de un deudor y su movimiento asociado en caja.
  Future<void> undoLastPaymentAtomic(int debtorId);
}
