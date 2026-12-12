import 'investment_account_repository.dart';
import 'investment_transfer_service.dart';
import 'transaction_repository.dart';

/// Jenis entitas yang bisa jadi sumber/tujuan transfer: dompet biasa
/// (termasuk Kantong, karena Kantong adalah akun biasa juga -- lihat
/// dokumentasi [Accounts]) atau akun investasi (RDN).
enum TransferEndpointType { wallet, investment }

/// Satu sisi (sumber atau tujuan) dari sebuah transfer universal.
class TransferEndpoint {
  final TransferEndpointType type;
  final String accountId;

  const TransferEndpoint({required this.type, required this.accountId});
}

/// Menangani transfer dana antara DUA endpoint APA PUN: dompet ke dompet,
/// Kantong ke Kantong (lintas dompet induk mana pun), dompet ke akun
/// investasi atau sebaliknya, dan akun investasi ke akun investasi lain.
///
/// Ini adalah lapisan paling atas yang dipakai UI (form transfer) --
/// cukup satu pemanggilan [transfer] dengan [TransferEndpoint] sumber dan
/// tujuan, lalu service ini yang menentukan jalur pencatatan yang benar
/// di baliknya (lewat [TransactionRepository] untuk sisi dompet/Kantong,
/// atau [InvestmentTransferService]/[InvestmentAccountRepository] untuk
/// sisi yang melibatkan akun investasi).
class UniversalTransferService {
  final TransactionRepository _transactionRepo;
  final InvestmentTransferService _investmentTransferService;
  final InvestmentAccountRepository _investmentAccountRepo;

  UniversalTransferService(
    this._transactionRepo,
    this._investmentTransferService,
    this._investmentAccountRepo,
  );

  Future<void> transfer({
    required TransferEndpoint from,
    required TransferEndpoint to,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final bothWallet =
        from.type == TransferEndpointType.wallet && to.type == TransferEndpointType.wallet;
    final bothInvestment = from.type == TransferEndpointType.investment &&
        to.type == TransferEndpointType.investment;

    if (bothWallet) {
      // Dompet/Kantong ke dompet/Kantong lain (lintas dompet induk mana
      // pun -- keduanya hanya akun biasa di tabel Accounts, jadi tidak
      // ada perbedaan perlakuan antara dompet murni dan Kantong di sini).
      await _transactionRepo.addTransaction(
        type: 'transfer',
        amount: amount,
        accountId: from.accountId,
        toAccountId: to.accountId,
        note: note,
        date: date ?? DateTime.now(),
      );
    } else if (bothInvestment) {
      await _investmentAccountRepo.transferBetweenInvestmentAccounts(
        fromInvestmentAccountId: from.accountId,
        toInvestmentAccountId: to.accountId,
        amount: amount,
        date: date,
        note: note,
      );
    } else if (from.type == TransferEndpointType.wallet &&
        to.type == TransferEndpointType.investment) {
      await _investmentTransferService.transferFromWalletToInvestment(
        fromAccountId: from.accountId,
        investmentAccountId: to.accountId,
        amount: amount,
        date: date,
        note: note,
      );
    } else {
      // from investment, to wallet
      await _investmentTransferService.transferFromInvestmentToWallet(
        investmentAccountId: from.accountId,
        toAccountId: to.accountId,
        amount: amount,
        date: date,
        note: note,
      );
    }
  }
}
