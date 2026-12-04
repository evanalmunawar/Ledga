import '../../core/database/app_database.dart';
import 'investment_account_repository.dart';
import 'transaction_repository.dart';

/// Mengoordinasikan transfer dana antara akun dompet biasa dan akun
/// investasi (RDN), supaya saldo kedua sisi tetap konsisten.
///
/// Dipisah dari [InvestmentAccountRepository] dan [TransactionRepository]
/// (bukan method di salah satunya) karena satu transfer di sini menyentuh
/// dua tabel berbeda (Transactions untuk sisi dompet, InvestmentCashFlows
/// untuk sisi akun investasi) yang masing-masing repository tidak perlu
/// saling bergantung satu sama lain.
class InvestmentTransferService {
  final AppDatabase _db;
  final TransactionRepository _transactionRepo;
  final InvestmentAccountRepository _investmentAccountRepo;

  InvestmentTransferService(
    this._db,
    this._transactionRepo,
    this._investmentAccountRepo,
  );

  /// Transfer dana dari akun dompet biasa KE akun investasi (top-up RDN).
  /// Dicatat sebagai pengeluaran pada akun dompet sumber, dan pergerakan
  /// kas transferIn pada akun investasi tujuan.
  Future<void> transferFromWalletToInvestment({
    required String fromAccountId,
    required String investmentAccountId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    await _db.transaction(() async {
      await _transactionRepo.addTransaction(
        type: 'expense',
        amount: amount,
        accountId: fromAccountId,
        note: note.isEmpty ? 'Transfer ke akun investasi' : note,
        date: effectiveDate,
      );
      await _investmentAccountRepo.transferIn(
        investmentAccountId: investmentAccountId,
        fromAccountId: fromAccountId,
        amount: amount,
        date: effectiveDate,
        note: note,
      );
    });
  }

  /// Transfer dana DARI akun investasi KE akun dompet biasa (tarik dana RDN).
  /// Dicatat sebagai pemasukan pada akun dompet tujuan, dan pergerakan kas
  /// transferOut pada akun investasi sumber.
  Future<void> transferFromInvestmentToWallet({
    required String investmentAccountId,
    required String toAccountId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    await _db.transaction(() async {
      await _transactionRepo.addTransaction(
        type: 'income',
        amount: amount,
        accountId: toAccountId,
        note: note.isEmpty ? 'Transfer dari akun investasi' : note,
        date: effectiveDate,
      );
      await _investmentAccountRepo.transferOut(
        investmentAccountId: investmentAccountId,
        toAccountId: toAccountId,
        amount: amount,
        date: effectiveDate,
        note: note,
      );
    });
  }
}
