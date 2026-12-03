import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import 'repository_providers.dart';

/// Stream semua akun aktif (belum diarsipkan).
final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAllAccounts();
});

/// Stream semua transaksi, terbaru lebih dulu.
final transactionsStreamProvider = StreamProvider<List<LedgerEntry>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchAllTransactions();
});

/// Stream kategori pengeluaran.
final expenseCategoriesProvider = StreamProvider((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategoriesByType('expense');
});

/// Stream kategori pemasukan.
final incomeCategoriesProvider = StreamProvider((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategoriesByType('income');
});

/// Menghitung total saldo dari seluruh akun (saldo awal + semua transaksi).
final totalBalanceProvider = FutureProvider<double>((ref) async {
  final accounts = await ref.watch(accountsStreamProvider.future);
  final repo = ref.watch(accountRepositoryProvider);

  double total = 0;
  for (final account in accounts) {
    total += await repo.getCurrentBalance(account.id);
  }
  return total;
});

/// Total pemasukan bulan berjalan.
final monthlyIncomeProvider = FutureProvider<double>((ref) async {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
  return ref.watch(transactionRepositoryProvider).getTotalIncome(start, end);
});

/// Total pengeluaran bulan berjalan.
final monthlyExpenseProvider = FutureProvider<double>((ref) async {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
  return ref.watch(transactionRepositoryProvider).getTotalExpense(start, end);
});
