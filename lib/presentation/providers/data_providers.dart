import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import 'period_filter_provider.dart';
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

/// Saldo per akun (accountId -> saldo saat ini), dihitung ulang otomatis
/// setiap kali ada perubahan pada akun ATAU transaksi.
///
/// Dibuat sebagai satu provider gabungan (bukan query per akun) supaya
/// jumlah query ke database tidak bertambah seiring banyaknya akun, dan
/// supaya seluruh turunannya (total saldo, kartu per akun) ikut reaktif
/// terhadap transaksi baru tanpa perlu reload manual.
final accountBalancesProvider = Provider<Map<String, double>>((ref) {
  final accounts = ref.watch(accountsStreamProvider).value ?? [];
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];

  final balances = <String, double>{
    for (final account in accounts) account.id: account.initialBalance,
  };

  for (final tx in transactions) {
    if (tx.type == 'income' && balances.containsKey(tx.accountId)) {
      balances[tx.accountId] = balances[tx.accountId]! + tx.amount;
    } else if (tx.type == 'expense' && balances.containsKey(tx.accountId)) {
      balances[tx.accountId] = balances[tx.accountId]! - tx.amount;
    } else if (tx.type == 'transfer') {
      if (balances.containsKey(tx.accountId)) {
        balances[tx.accountId] = balances[tx.accountId]! - tx.amount;
      }
      if (tx.toAccountId != null && balances.containsKey(tx.toAccountId)) {
        balances[tx.toAccountId!] = balances[tx.toAccountId!]! + tx.amount;
      }
    }
  }

  return balances;
});

/// Total saldo dari seluruh akun. Reaktif terhadap akun dan transaksi.
final totalBalanceProvider = Provider<double>((ref) {
  final balances = ref.watch(accountBalancesProvider);
  return balances.values.fold<double>(0, (sum, balance) => sum + balance);
});

/// Total pemasukan bulan berjalan. Reaktif terhadap transaksi baru.
final monthlyIncomeProvider = Provider<double>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 1);

  return transactions
      .where((tx) =>
          tx.type == 'income' &&
          !tx.date.isBefore(start) &&
          tx.date.isBefore(end))
      .fold<double>(0, (sum, tx) => sum + tx.amount);
});

/// Total pengeluaran bulan berjalan. Reaktif terhadap transaksi baru.
final monthlyExpenseProvider = Provider<double>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 1);

  return transactions
      .where((tx) =>
          tx.type == 'expense' &&
          !tx.date.isBefore(start) &&
          tx.date.isBefore(end))
      .fold<double>(0, (sum, tx) => sum + tx.amount);
});

/// Daftar transaksi yang sudah difilter sesuai periode aktif
/// ([periodFilterProvider]), terbaru lebih dulu. Dipakai di layar Transaksi.
final filteredTransactionsProvider = Provider<List<LedgerEntry>>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final filter = ref.watch(periodFilterProvider);

  if (filter.type == PeriodType.all) return transactions;

  return transactions
      .where((tx) =>
          !tx.date.isBefore(filter.start) && tx.date.isBefore(filter.endExclusive))
      .toList();
});

/// Total pemasukan pada periode yang sedang difilter di layar Transaksi.
final filteredIncomeProvider = Provider<double>((ref) {
  return ref
      .watch(filteredTransactionsProvider)
      .where((tx) => tx.type == 'income')
      .fold<double>(0, (sum, tx) => sum + tx.amount);
});

/// Total pengeluaran pada periode yang sedang difilter di layar Transaksi.
final filteredExpenseProvider = Provider<double>((ref) {
  return ref
      .watch(filteredTransactionsProvider)
      .where((tx) => tx.type == 'expense')
      .fold<double>(0, (sum, tx) => sum + tx.amount);
});
