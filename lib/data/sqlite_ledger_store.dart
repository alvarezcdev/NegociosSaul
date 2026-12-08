import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/cash_movement.dart';
import '../models/debtor.dart';
import '../models/product.dart';
import 'ledger_store.dart';

/// Implementación SQLite offline-first para Android/iOS.
class SqliteLedgerStore implements LedgerStore {
  SqliteLedgerStore({Database? database}) : _db = database;

  static const String _dbName = 'caja_negocio_colombia.db';
  static const int _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final String dbPath = await getDatabasesPath();
    final String fullPath = p.join(dbPath, _dbName);
    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onConfigure: (Database db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (Database db, int version) async {
        await db.execute('''
          CREATE TABLE products (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            sale_price_cop INTEGER NOT NULL,
            cost_cop INTEGER NOT NULL DEFAULT 0,
            active INTEGER NOT NULL DEFAULT 1,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE debtors (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            customer_name TEXT NOT NULL,
            phone TEXT NOT NULL DEFAULT '',
            concept TEXT NOT NULL,
            original_amount_cop INTEGER NOT NULL,
            due_date TEXT,
            paid_at TEXT,
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE debt_payments (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            debtor_id INTEGER NOT NULL,
            amount_cop INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            paid_at TEXT NOT NULL,
            FOREIGN KEY (debtor_id) REFERENCES debtors(id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE cash_movements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            amount_cop INTEGER NOT NULL,
            description TEXT NOT NULL,
            product_id INTEGER,
            debtor_id INTEGER,
            occurred_at TEXT NOT NULL,
            FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE SET NULL,
            FOREIGN KEY (debtor_id) REFERENCES debtors(id) ON DELETE SET NULL
          )
        ''');
      },
    );
    return _db!;
  }

  @override
  Future<List<Product>> getProducts({bool includeInactive = true}) async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'products',
      where: includeInactive ? null : 'active = 1',
      orderBy: 'active DESC, name COLLATE NOCASE ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  @override
  Future<Product> insertProduct(Product product) async {
    final Database db = await database;
    final int id = await db.insert('products', product.toMap());
    return product.copyWith(id: id);
  }

  @override
  Future<void> updateProduct(Product product) async {
    if (product.id == null) {
      throw ArgumentError('El producto debe tener id para actualizarse.');
    }
    final Database db = await database;
    await db.update(
      'products',
      product.toMap(),
      where: 'id = ?',
      whereArgs: <Object?>[product.id],
    );
  }

  @override
  Future<List<CashMovement>> getCashMovements() async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'cash_movements',
      orderBy: 'occurred_at DESC, id DESC',
    );
    return rows.map(CashMovement.fromMap).toList();
  }

  @override
  Future<CashMovement> insertCashMovement(CashMovement movement) async {
    final Database db = await database;
    final int id = await db.insert('cash_movements', movement.toMap());
    return movement.copyWith(id: id);
  }

  @override
  Future<List<Debtor>> getDebtors() async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery('''
      SELECT d.*, COALESCE(SUM(p.amount_cop), 0) AS paid_sum
      FROM debtors d
      LEFT JOIN debt_payments p ON p.debtor_id = d.id
      GROUP BY d.id
      ORDER BY d.created_at DESC, d.id DESC
    ''');
    return rows
        .map(
          (Map<String, Object?> row) => Debtor.fromMap(
            row,
            paidAmountCop: (row['paid_sum'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  @override
  Future<Debtor?> getDebtorById(int id) async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.rawQuery(
      '''
      SELECT d.*, COALESCE(SUM(p.amount_cop), 0) AS paid_sum
      FROM debtors d
      LEFT JOIN debt_payments p ON p.debtor_id = d.id
      WHERE d.id = ?
      GROUP BY d.id
      ''',
      <Object?>[id],
    );
    if (rows.isEmpty) return null;
    final Map<String, Object?> row = rows.first;
    return Debtor.fromMap(
      row,
      paidAmountCop: (row['paid_sum'] as int?) ?? 0,
    );
  }

  @override
  Future<Debtor> insertDebtor(Debtor debtor) async {
    final Database db = await database;
    final int id = await db.insert('debtors', debtor.toMap());
    return debtor.copyWith(id: id);
  }

  @override
  Future<List<DebtPayment>> getPaymentsForDebtor(int debtorId) async {
    final Database db = await database;
    final List<Map<String, Object?>> rows = await db.query(
      'debt_payments',
      where: 'debtor_id = ?',
      whereArgs: <Object?>[debtorId],
      orderBy: 'paid_at DESC, id DESC',
    );
    return rows.map(DebtPayment.fromMap).toList();
  }

  @override
  Future<void> applyDebtPaymentAtomic({
    required Debtor debtor,
    required DebtPayment payment,
    required CashMovement cashIncome,
    required bool markAsPaid,
  }) async {
    final Database db = await database;
    await db.transaction((Transaction txn) async {
      await txn.insert('debt_payments', payment.toMap());
      await txn.insert('cash_movements', cashIncome.toMap());
      if (markAsPaid) {
        await txn.update(
          'debtors',
          <String, Object?>{'paid_at': payment.paidAt.toIso8601String()},
          where: 'id = ?',
          whereArgs: <Object?>[debtor.id],
        );
      }
    });
  }

  @override
  Future<void> undoLastPaymentAtomic(int debtorId) async {
    final Database db = await database;
    await db.transaction((Transaction txn) async {
      final List<Map<String, Object?>> lastPayments = await txn.query(
        'debt_payments',
        where: 'debtor_id = ?',
        whereArgs: <Object?>[debtorId],
        orderBy: 'paid_at DESC, id DESC',
        limit: 1,
      );

      if (lastPayments.isNotEmpty) {
        final Map<String, Object?> lastPayment = lastPayments.first;
        final int paymentId = lastPayment['id'] as int;
        final int amountCop = lastPayment['amount_cop'] as int;
        final String paidAt = lastPayment['paid_at'] as String;

        await txn.delete(
          'debt_payments',
          where: 'id = ?',
          whereArgs: <Object?>[paymentId],
        );

        final List<Map<String, Object?>> matchingMovements = await txn.query(
          'cash_movements',
          where: 'debtor_id = ? AND type = ? AND amount_cop = ? AND occurred_at = ?',
          whereArgs: <Object?>[
            debtorId,
            CashMovementType.debtPayment.dbValue,
            amountCop,
            paidAt,
          ],
          orderBy: 'id DESC',
          limit: 1,
        );
        if (matchingMovements.isNotEmpty) {
          await txn.delete(
            'cash_movements',
            where: 'id = ?',
            whereArgs: <Object?>[matchingMovements.first['id']],
          );
        }
      }

      await txn.update(
        'debtors',
        <String, Object?>{'paid_at': null},
        where: 'id = ?',
        whereArgs: <Object?>[debtorId],
      );
    });
  }
}
