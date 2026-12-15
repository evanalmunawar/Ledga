import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import 'transaction_repository.dart';

class DebtRepository {
  final AppDatabase _db;
  final TransactionRepository _transactions;
  final _uuid = const Uuid();

  DebtRepository(this._db, this._transactions);

  Stream<List<Debt>> watchDebts() => (_db.select(_db.debts)
        ..orderBy([(d) => OrderingTerm.desc(d.createdAt)]))
      .watch();

  Stream<List<DebtPayment>> watchAllPayments() =>
      _db.select(_db.debtPayments).watch();

  Stream<List<DebtPayment>> watchPayments(String debtId) =>
      (_db.select(_db.debtPayments)
            ..where((p) => p.debtId.equals(debtId))
            ..orderBy([(p) => OrderingTerm.desc(p.date)]))
          .watch();

  /// Mencatat utang/piutang baru. Jika [accountId] diisi, perpindahan dana
  /// awalnya ikut dicatat di dompet: utang saya = pemasukan (dana diterima),
  /// piutang = pengeluaran (dana diberikan / menalangi).
  Future<void> addDebt({
    required String direction,
    required String kind,
    required String name,
    String note = '',
    required double principal,
    String interestMethod = 'none',
    double interestRate = 0,
    int? tenorMonths,
    required DateTime startDate,
    DateTime? dueDate,
    String? accountId,
  }) =>
      _db.transaction(() async {
        String? txId;
        if (accountId != null) {
          txId = _uuid.v4();
          final mine = direction == 'owed_by_me';
          await _transactions.addTransaction(
            id: txId,
            type: mine ? 'income' : 'expense',
            amount: principal,
            accountId: accountId,
            note: mine ? 'Pinjaman dari $name' : 'Dipinjamkan / talangan untuk $name',
            date: startDate,
          );
        }
        await _db.into(_db.debts).insert(DebtsCompanion.insert(
              id: _uuid.v4(),
              direction: direction,
              kind: kind,
              name: name,
              principal: principal,
              startDate: startDate,
              note: Value(note),
              interestMethod: Value(interestMethod),
              interestRate: Value(interestRate),
              tenorMonths: Value(tenorMonths),
              dueDate: Value(dueDate),
              transactionId: Value(txId),
            ));
      });

  /// Mencatat satu pembayaran. Utang saya = uang keluar dari dompet;
  /// piutang = uang masuk ke dompet.
  Future<void> addPayment({
    required Debt debt,
    required double amount,
    required DateTime date,
    String note = '',
    String? accountId,
  }) =>
      _db.transaction(() async {
        String? txId;
        if (accountId != null) {
          txId = _uuid.v4();
          final mine = debt.direction == 'owed_by_me';
          await _transactions.addTransaction(
            id: txId,
            type: mine ? 'expense' : 'income',
            amount: amount,
            accountId: accountId,
            note: mine ? 'Bayar utang ke ${debt.name}' : 'Pembayaran dari ${debt.name}',
            date: date,
          );
        }
        await _db.into(_db.debtPayments).insert(DebtPaymentsCompanion.insert(
              id: _uuid.v4(),
              debtId: debt.id,
              amount: amount,
              date: date,
              note: Value(note),
              transactionId: Value(txId),
            ));
      });

  /// Menghapus pembayaran beserta transaksi dompet yang terkait.
  Future<void> deletePayment(DebtPayment payment) => _db.transaction(() async {
        final txId = payment.transactionId;
        if (txId != null) await _transactions.deleteTransaction(txId);
        await (_db.delete(_db.debtPayments)..where((p) => p.id.equals(payment.id)))
            .go();
      });

  /// Menghapus utang, seluruh pembayarannya, dan transaksi dompet terkait.
  Future<void> deleteDebt(Debt debt) => _db.transaction(() async {
        final payments = await (_db.select(_db.debtPayments)
              ..where((p) => p.debtId.equals(debt.id)))
            .get();
        for (final p in payments) {
          if (p.transactionId != null) {
            await _transactions.deleteTransaction(p.transactionId!);
          }
        }
        if (debt.transactionId != null) {
          await _transactions.deleteTransaction(debt.transactionId!);
        }
        await (_db.delete(_db.debtPayments)..where((p) => p.debtId.equals(debt.id)))
            .go();
        await (_db.delete(_db.debts)..where((d) => d.id.equals(debt.id))).go();
      });
}
