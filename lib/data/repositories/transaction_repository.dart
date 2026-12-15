import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Lapisan akses data untuk transaksi (pemasukan, pengeluaran, transfer).
class TransactionRepository {
  final AppDatabase _db;

  TransactionRepository(this._db);

  /// Stream seluruh transaksi, terbaru lebih dulu.
  Stream<List<LedgerEntry>> watchAllTransactions() {
    return (_db.select(_db.transactions)
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  /// Stream transaksi dalam rentang tanggal tertentu (inklusif).
  Stream<List<LedgerEntry>> watchTransactionsInRange(
    DateTime start,
    DateTime end,
  ) {
    return (_db.select(_db.transactions)
          ..where((t) => t.date.isBiggerOrEqualValue(start))
          ..where((t) => t.date.isSmallerOrEqualValue(end))
          ..orderBy([(t) => OrderingTerm.desc(t.date)]))
        .watch();
  }

  Future<void> addTransaction({
    String? id,
    required String type,
    required double amount,
    required String accountId,
    String? toAccountId,
    String? categoryId,
    String note = '',
    required DateTime date,
  }) {
    return _db.into(_db.transactions).insert(
          TransactionsCompanion.insert(
            id: id ?? _uuid.v4(),
            type: type,
            amount: amount,
            accountId: accountId,
            toAccountId: Value(toAccountId),
            categoryId: Value(categoryId),
            note: Value(note),
            date: date,
          ),
        );
  }

  /// True jika transaksi ini pasangan dari arus kas akun investasi.
  /// Mengeditnya sendirian akan membuat saldo kedua sisi tidak cocok.
  Future<bool> isInvestmentTransfer(LedgerEntry tx) async {
    final rows = await (_db.select(_db.investmentCashFlows)
          ..where((c) => c.relatedAccountId.equals(tx.accountId))
          ..where((c) => c.amount.equals(tx.amount))
          ..where((c) => c.date.equals(tx.date)))
        .get();
    return rows.isNotEmpty;
  }

  Future<void> deleteTransaction(String id) {
    return _db.transaction(() async {
      await (_db.delete(_db.transactionDetails)
            ..where((d) => d.transactionId.equals(id)))
          .go();
      await (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
    });
  }

  Future<void> updateTransaction(LedgerEntry transaction) {
    return _db.update(_db.transactions).replace(transaction);
  }

  /// Total pemasukan dalam rentang tanggal tertentu.
  Future<double> getTotalIncome(DateTime start, DateTime end) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.type.equals('income'))
          ..where((t) => t.date.isBiggerOrEqualValue(start))
          ..where((t) => t.date.isSmallerOrEqualValue(end)))
        .get();
    return rows.fold<double>(0, (sum, tx) => sum + tx.amount);
  }

  /// Total pengeluaran dalam rentang tanggal tertentu.
  Future<double> getTotalExpense(DateTime start, DateTime end) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) => t.type.equals('expense'))
          ..where((t) => t.date.isBiggerOrEqualValue(start))
          ..where((t) => t.date.isSmallerOrEqualValue(end)))
        .get();
    return rows.fold<double>(0, (sum, tx) => sum + tx.amount);
  }
}
