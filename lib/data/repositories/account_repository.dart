import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Dilempar saat ada upaya menghapus Kantong Utama sebuah dompet, yang
/// tidak diperbolehkan (lihat dokumentasi [Accounts] dan
/// [AccountRepository.deleteAccountPermanently]).
class MainPocketCannotBeDeletedException implements Exception {
  @override
  String toString() =>
      'Kantong Utama tidak bisa dihapus, hanya bisa diganti nama.';
}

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

  /// Membuat dompet baru (BUKAN Kantong -- gunakan [addPocket] untuk itu).
  ///
  /// Jika [usesPockets] true, dompet ini tidak akan pernah menyimpan
  /// saldo/transaksi langsung pada dirinya sendiri (lihat dokumentasi di
  /// [Accounts]) -- sebagai gantinya, satu Kantong Utama otomatis dibuat
  /// di dalamnya dalam transaksi yang sama, memakai [initialBalance] yang
  /// diberikan (dompet itu sendiri selalu dibuat dengan saldo awal nol).
  /// [usesPockets] tidak bisa diubah lagi setelah dompet ini dibuat.
  Future<void> addWallet({
    required String name,
    required String type,
    required String currency,
    required double initialBalance,
    required int colorValue,
    required bool usesPockets,
    String? accountHolderName,
    String? accountNumber,
    double? interestRate,
    String? interestFrequency,
    double? interestTaxPercent,
    double? interestTaxFreeUpTo,
    DateTime? interestSettledUntil,
  }) async {
    final walletId = _uuid.v4();
    await _db.transaction(() async {
      await _db.into(_db.accounts).insert(
            AccountsCompanion.insert(
              id: walletId,
              name: name,
              type: type,
              currency: Value(currency),
              // Dompet berkantong selalu bersaldo nol -- saldo sungguhan
              // ada di Kantong Utama yang dibuat di bawah.
              initialBalance: Value(usesPockets ? 0 : initialBalance),
              colorValue: Value(colorValue),
              usesPockets: Value(usesPockets),
              accountHolderName: Value(accountHolderName),
              accountNumber: Value(accountNumber),
              interestRate: Value(interestRate),
              interestFrequency: Value(interestFrequency),
              interestTaxPercent: Value(interestTaxPercent),
              interestTaxFreeUpTo: Value(interestTaxFreeUpTo),
              interestSettledUntil: Value(interestSettledUntil),
            ),
          );

      if (usesPockets) {
        await _db.into(_db.accounts).insert(
              AccountsCompanion.insert(
                id: _uuid.v4(),
                name: 'Kantong Utama',
                type: type,
                currency: Value(currency),
                initialBalance: Value(initialBalance),
                colorValue: Value(colorValue),
                parentAccountId: Value(walletId),
                isMainPocket: const Value(true),
              ),
            );
      }
    });
  }

  /// Menambah Kantong baru yang menempel ke dompet [parentAccountId].
  /// [parentAccountId] harus menunjuk ke dompet dengan usesPockets true
  /// (pemanggil/UI bertanggung jawab memvalidasi ini sebelum memanggil).
  Future<void> addPocket({
    required String name,
    required String parentAccountId,
    required String type,
    required String currency,
    required double initialBalance,
    required int colorValue,
    String? accountHolderName,
    String? accountNumber,
    double? interestRate,
    String? interestFrequency,
    double? interestTaxPercent,
    double? interestTaxFreeUpTo,
    DateTime? interestSettledUntil,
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
            accountHolderName: Value(accountHolderName),
            accountNumber: Value(accountNumber),
            interestRate: Value(interestRate),
            interestFrequency: Value(interestFrequency),
            interestTaxPercent: Value(interestTaxPercent),
            interestTaxFreeUpTo: Value(interestTaxFreeUpTo),
            interestSettledUntil: Value(interestSettledUntil),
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
  ///
  /// Melempar [MainPocketCannotBeDeletedException] jika [accountId]
  /// menunjuk ke Kantong Utama sebuah dompet -- Kantong Utama hanya boleh
  /// diganti nama, tidak pernah dihapus (lihat dokumentasi [Accounts]).
  /// Menghapus dompet induknya sendiri (yang otomatis ikut menghapus
  /// Kantong Utama di dalamnya) tetap diperbolehkan.
  Future<void> deleteAccountPermanently(String accountId) async {
    final target =
        await (_db.select(_db.accounts)..where((a) => a.id.equals(accountId)))
            .getSingleOrNull();
    if (target != null && target.isMainPocket) {
      throw MainPocketCannotBeDeletedException();
    }

    await _db.transaction(() async {
      final pockets = await (_db.select(_db.accounts)
            ..where((a) => a.parentAccountId.equals(accountId)))
          .get();

      final removedIds = [accountId, ...pockets.map((p) => p.id)];
      await (_db.delete(_db.recurringRules)
            ..where((r) => r.accountId.isIn(removedIds)))
          .go();

      // Target tabungan yang menaut ke akun ini kembali ke mode manual.
      await (_db.update(_db.savingsGoals)
            ..where((g) => g.accountId.isIn(removedIds)))
          .write(const SavingsGoalsCompanion(accountId: Value(null)));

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
      // Detail transaksi milik transaksi yang baru saja terhapus.
      await _db.customStatement(
        'DELETE FROM transaction_details WHERE transaction_id NOT IN '
        '(SELECT id FROM transactions)',
      );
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
