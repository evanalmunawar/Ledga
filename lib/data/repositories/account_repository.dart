import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Lapisan akses data untuk akun/dompet (kas, bank, e-wallet).
class AccountRepository {
  final AppDatabase _db;

  AccountRepository(this._db);

  /// Stream semua akun yang belum diarsipkan, diurutkan dari yang terbaru dibuat.
  Stream<List<Account>> watchAllAccounts() {
    return (_db.select(_db.accounts)
          ..where((a) => a.isArchived.equals(false))
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .watch();
  }

  Future<List<Account>> getAllAccounts() {
    return (_db.select(_db.accounts)..where((a) => a.isArchived.equals(false)))
        .get();
  }

  Future<void> addAccount({
    required String name,
    required String type,
    required String currency,
    required double initialBalance,
    required int colorValue,
  }) {
    return _db.into(_db.accounts).insert(
          AccountsCompanion.insert(
            id: _uuid.v4(),
            name: name,
            type: type,
            currency: Value(currency),
            initialBalance: Value(initialBalance),
            colorValue: Value(colorValue),
          ),
        );
  }

  Future<void> updateAccount(Account account) {
    return _db.update(_db.accounts).replace(account);
  }

  Future<void> archiveAccount(String id) {
    return (_db.update(_db.accounts)..where((a) => a.id.equals(id)))
        .write(const AccountsCompanion(isArchived: Value(true)));
  }

  /// Menghitung saldo saat ini sebuah akun: saldo awal + semua pemasukan -
  /// semua pengeluaran + transfer masuk - transfer keluar.
  Future<double> getCurrentBalance(String accountId) async {
    final account = await (_db.select(_db.accounts)
          ..where((a) => a.id.equals(accountId)))
        .getSingle();

    final transactions = await (_db.select(_db.transactions)
          ..where((t) =>
              t.accountId.equals(accountId) | t.toAccountId.equals(accountId)))
        .get();

    double balance = account.initialBalance;
    for (final tx in transactions) {
      if (tx.type == 'income' && tx.accountId == accountId) {
        balance += tx.amount;
      } else if (tx.type == 'expense' && tx.accountId == accountId) {
        balance -= tx.amount;
      } else if (tx.type == 'transfer') {
        if (tx.accountId == accountId) {
          balance -= tx.amount;
        }
        if (tx.toAccountId == accountId) {
          balance += tx.amount;
        }
      }
    }
    return balance;
  }
}
