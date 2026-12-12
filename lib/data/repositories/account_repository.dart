import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Lapisan akses data untuk akun/dompet (kas, bank, e-wallet).
class AccountRepository {
  final AppDatabase _db;

  AccountRepository(this._db);

  /// Stream semua akun yang belum diarsipkan, diurutkan dari yang terbaru
  /// dibuat. Mencakup dompet biasa MAUPUN Kantong (akun dengan
  /// parentAccountId terisi) -- gunakan [watchTopLevelAccounts] atau
  /// [watchPocketsOf] jika perlu membedakan keduanya.
  Stream<List<Account>> watchAllAccounts() {
    return (_db.select(_db.accounts)
          ..where((a) => a.isArchived.equals(false))
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .watch();
  }

  /// Stream hanya dompet biasa (BUKAN Kantong) -- yaitu akun yang
  /// parentAccountId-nya null. Dipakai di layar Dompet untuk menampilkan
  /// dompet sebagai kelompok utama, dengan Kantong-nya ditampilkan
  /// menyatu di bawah tiap dompet lewat [watchPocketsOf].
  Stream<List<Account>> watchTopLevelAccounts() {
    return (_db.select(_db.accounts)
          ..where((a) => a.isArchived.equals(false) & a.parentAccountId.isNull())
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .watch();
  }

  /// Stream seluruh Kantong yang menempel pada dompet [parentAccountId].
  Stream<List<Account>> watchPocketsOf(String parentAccountId) {
    return (_db.select(_db.accounts)
          ..where((a) =>
              a.isArchived.equals(false) & a.parentAccountId.equals(parentAccountId))
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .watch();
  }

  Future<List<Account>> getAllAccounts() {
    return (_db.select(_db.accounts)..where((a) => a.isArchived.equals(false)))
        .get();
  }

  /// Menambah akun baru: dompet biasa jika [parentAccountId] null, atau
  /// Kantong yang menempel ke dompet [parentAccountId] jika diisi.
  ///
  /// Pemanggil (UI) bertanggung jawab memastikan [parentAccountId] yang
  /// diberikan menunjuk ke dompet biasa (bukan Kantong lain) -- lihat
  /// dokumentasi di [Accounts] soal aturan ini.
  Future<void> addAccount({
    required String name,
    required String type,
    required String currency,
    required double initialBalance,
    required int colorValue,
    String? parentAccountId,
  }) {
    return _db.into(_db.accounts).insert(
          AccountsCompanion.insert(
            id: _uuid.v4(),
            name: name,
            type: type,
            currency: Value(currency),
            initialBalance: Value(initialBalance),
            colorValue: Value(colorValue),
            parentAccountId: Value(parentAccountId),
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

  /// Menghitung berapa banyak transaksi yang terkait dengan akun ini
  /// (sebagai accountId maupun toAccountId). Dipakai untuk memperingatkan
  /// pengguna sebelum menghapus akun secara permanen.
  Future<int> countRelatedTransactions(String accountId) async {
    final rows = await (_db.select(_db.transactions)
          ..where((t) =>
              t.accountId.equals(accountId) | t.toAccountId.equals(accountId)))
        .get();
    return rows.length;
  }

  /// Menghitung berapa banyak Kantong yang menempel pada dompet ini.
  /// Dipakai untuk memperingatkan pengguna sebelum menghapus dompet,
  /// karena menghapus dompet ikut menghapus seluruh Kantong di dalamnya
  /// (lihat [deleteAccountPermanently]).
  Future<int> countPockets(String accountId) async {
    final rows = await (_db.select(_db.accounts)
          ..where((a) => a.parentAccountId.equals(accountId)))
        .get();
    return rows.length;
  }

  /// Menghapus akun secara permanen beserta seluruh transaksi yang
  /// terkait dengannya, DAN seluruh Kantong di dalamnya jika akun ini
  /// adalah dompet biasa (beserta transaksi milik tiap Kantong itu juga).
  /// Seluruhnya dalam satu transaksi atomic -- baik akun ini dompet
  /// biasa dengan banyak Kantong, atau sebuah Kantong tunggal, cukup
  /// panggil method ini sekali dengan id akun yang mau dihapus.
  ///
  /// Operasi ini tidak bisa dibatalkan, jadi UI wajib meminta konfirmasi
  /// dari pengguna sebelum memanggil method ini.
  Future<void> deleteAccountPermanently(String accountId) async {
    await _db.transaction(() async {
      final pockets = await (_db.select(_db.accounts)
            ..where((a) => a.parentAccountId.equals(accountId)))
          .get();

      for (final pocket in pockets) {
        await (_db.delete(_db.transactions)
              ..where((t) =>
                  t.accountId.equals(pocket.id) | t.toAccountId.equals(pocket.id)))
            .go();
        // Riwayat top-up/tarik akun investasi yang pernah menunjuk ke
        // Kantong ini juga perlu dibersihkan, supaya tidak tertinggal
        // sebagai referensi ke akun yang sudah tidak ada (lihat catatan
        // yang sama di bawah untuk dompet/akun utamanya).
        await (_db.update(_db.investmentCashFlows)
              ..where((cf) => cf.relatedAccountId.equals(pocket.id)))
            .write(const InvestmentCashFlowsCompanion(relatedAccountId: Value(null)));
      }
      if (pockets.isNotEmpty) {
        await (_db.delete(_db.accounts)
              ..where((a) => a.parentAccountId.equals(accountId)))
            .go();
      }

      await (_db.delete(_db.transactions)
            ..where((t) =>
                t.accountId.equals(accountId) |
                t.toAccountId.equals(accountId)))
          .go();
      // Dompet/akun ini mungkin pernah dipakai transfer ke/dari akun
      // investasi (top-up/tarik RDN) -- riwayat itu disimpan di
      // InvestmentCashFlows.relatedAccountId, bukan di Transactions, jadi
      // perlu dibersihkan terpisah supaya tidak jadi referensi menggantung
      // ke akun yang sudah dihapus. Baris cash flow-nya sendiri tetap
      // dipertahankan (riwayat nilai pergerakan kas RDN tetap valid),
      // hanya tautan ke akun dompetnya yang dikosongkan.
      await (_db.update(_db.investmentCashFlows)
            ..where((cf) => cf.relatedAccountId.equals(accountId)))
          .write(const InvestmentCashFlowsCompanion(relatedAccountId: Value(null)));
      await (_db.delete(_db.accounts)..where((a) => a.id.equals(accountId)))
          .go();
    });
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
