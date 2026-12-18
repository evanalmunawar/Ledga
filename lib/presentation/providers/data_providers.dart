import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/currency_converter.dart';
import 'exchange_rate_provider.dart';
import 'period_filter_provider.dart';
import 'repository_providers.dart';
import 'transaction_filter_provider.dart';

/// Stream semua akun aktif (belum diarsipkan), termasuk Kantong.
final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(accountRepositoryProvider).watchAllAccounts();
});

/// Stream hanya dompet biasa (BUKAN Kantong), untuk ditampilkan sebagai
/// kelompok utama di layar Dompet.
final topLevelAccountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(accountRepositoryProvider).watchTopLevelAccounts();
});

/// Memetakan parentAccountId -> daftar Kantong miliknya, dari seluruh akun
/// yang sudah di-watch lewat [accountsStreamProvider]. Dipakai di layar
/// Dompet untuk menampilkan Kantong menyatu di bawah tiap dompet induknya
/// tanpa query terpisah per dompet.
final pocketsByParentProvider = Provider<Map<String, List<Account>>>((ref) {
  final accounts = ref.watch(accountsStreamProvider).value ?? [];
  final map = <String, List<Account>>{};
  for (final account in accounts) {
    final parentId = account.parentAccountId;
    if (parentId != null) {
      map.putIfAbsent(parentId, () => []).add(account);
    }
  }
  return map;
});

/// Akun yang BOLEH dipakai sebagai sumber/tujuan transaksi atau transfer:
/// dompet biasa (usesPockets false) dan seluruh Kantong, TAPI BUKAN
/// dompet yang usesPockets true -- dompet semacam itu hanya wadah
/// pengelompokan, saldonya selalu nol dan tidak pernah dipakai langsung
/// (lihat dokumentasi [Accounts]). Dipakai di form tambah transaksi dan
/// form transfer sebagai daftar pilihan akun.
final transactableAccountsProvider = Provider<List<Account>>((ref) {
  final accounts = ref.watch(accountsStreamProvider).value ?? [];
  return accounts.where((a) => !a.usesPockets).toList();
});

/// Stream semua transaksi, terbaru lebih dulu.
final transactionsStreamProvider = StreamProvider<List<LedgerEntry>>((ref) {
  return ref.watch(transactionRepositoryProvider).watchAllTransactions();
});

/// Detail tambahan transaksi (opsional), dipetakan transactionId -> detail.
final transactionDetailsStreamProvider = StreamProvider<List<TransactionDetail>>((ref) {
  return ref.watch(transactionDetailRepositoryProvider).watchAll();
});

final transactionDetailsMapProvider = Provider<Map<String, TransactionDetail>>((ref) {
  final list = ref.watch(transactionDetailsStreamProvider).value ?? [];
  return {for (final d in list) d.transactionId: d};
});

/// Stream kategori pengeluaran.
final expenseCategoriesProvider = StreamProvider((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategoriesByType('expense');
});

/// Stream kategori pemasukan.
final incomeCategoriesProvider = StreamProvider((ref) {
  return ref.watch(categoryRepositoryProvider).watchCategoriesByType('income');
});

/// Saldo per akun (accountId -> saldo saat ini), dalam mata uang ASLI
/// masing-masing akun (belum dikonversi). Dihitung ulang otomatis setiap
/// kali ada perubahan pada akun ATAU transaksi.
///
/// Dibuat sebagai satu provider gabungan (bukan query per akun) supaya
/// jumlah query ke database tidak bertambah seiring banyaknya akun, dan
/// supaya seluruh turunannya (total saldo, kartu per akun) ikut reaktif
/// terhadap transaksi baru tanpa perlu reload manual.
///
/// Untuk menampilkan saldo satu akun apa adanya (mis. kartu di halaman
/// Dompet), nilai di sini sudah benar dan tidak perlu dikonversi -- akun
/// USD memang seharusnya menampilkan saldo dalam USD. Konversi ke IDR
/// hanya diperlukan saat MENJUMLAHKAN nilai lintas akun berbeda mata uang
/// (lihat [totalBalanceProvider]).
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

/// Memetakan accountId -> kode mata uang akun tersebut. Dipakai untuk
/// mengetahui mata uang sebuah transaksi lewat accountId-nya, karena
/// Transaction sendiri tidak menyimpan currency secara langsung.
final _accountCurrencyMapProvider = Provider<Map<String, String>>((ref) {
  final accounts = ref.watch(accountsStreamProvider).value ?? [];
  return {for (final account in accounts) account.id: account.currency};
});

/// Total saldo dari seluruh akun, DIKONVERSI ke IDR memakai kurs yang
/// sedang aktif (lihat [exchangeRateProvider]) sehingga akun bermata uang
/// USD tidak ikut terjumlah mentah-mentah ke saldo IDR. Reaktif terhadap
/// akun, transaksi, dan perubahan kurs.
final totalBalanceProvider = Provider<double>((ref) {
  final balances = ref.watch(accountBalancesProvider);
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;

  double total = 0;
  balances.forEach((accountId, balance) {
    final currency = currencyMap[accountId] ?? AppConstants.currencyIdr;
    total += convertToIdr(amount: balance, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  });
  return total;
});

/// True jika ada akun USD DAN kurs belum pernah diatur sama sekali --
/// dalam kondisi ini, [totalBalanceProvider] tidak sepenuhnya akurat
/// karena saldo USD belum bisa dikonversi. UI (mis. kartu saldo di
/// Beranda) sebaiknya menampilkan peringatan saat ini bernilai true.
final totalBalanceNeedsExchangeRateProvider = Provider<bool>((ref) {
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final hasUsdAccount = currencyMap.values.contains(AppConstants.currencyUsd);
  final rate = ref.watch(exchangeRateProvider).rate;
  return hasUsdAccount && rate == null;
});

/// Total pemasukan bulan berjalan, dikonversi ke IDR lintas mata uang.
/// Reaktif terhadap transaksi baru dan perubahan kurs.
final monthlyIncomeProvider = Provider<double>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 1);

  return transactions
      .where((tx) =>
          tx.type == 'income' && !tx.date.isBefore(start) && tx.date.isBefore(end))
      .fold<double>(0, (sum, tx) {
    final currency = currencyMap[tx.accountId] ?? AppConstants.currencyIdr;
    return sum +
        convertToIdr(amount: tx.amount, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  });
});

/// Pengeluaran 7 hari terakhir dalam IDR; indeks 6 adalah hari ini.
final weeklyExpenseProvider = Provider<List<double>>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;
  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final days = List<double>.filled(7, 0);
  for (final tx in transactions) {
    if (tx.type != 'expense') continue;
    final day = DateTime.utc(tx.date.year, tx.date.month, tx.date.day);
    final diff = today.difference(day).inDays;
    if (diff < 0 || diff > 6) continue;
    final currency = currencyMap[tx.accountId] ?? AppConstants.currencyIdr;
    days[6 - diff] += convertToIdr(
        amount: tx.amount, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  }
  return days;
});

/// Total pengeluaran bulan berjalan, dikonversi ke IDR lintas mata uang.
/// Reaktif terhadap transaksi baru dan perubahan kurs.
final monthlyExpenseProvider = Provider<double>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 1);
  final end = DateTime(now.year, now.month + 1, 1);

  return transactions
      .where((tx) =>
          tx.type == 'expense' && !tx.date.isBefore(start) && tx.date.isBefore(end))
      .fold<double>(0, (sum, tx) {
    final currency = currencyMap[tx.accountId] ?? AppConstants.currencyIdr;
    return sum +
        convertToIdr(amount: tx.amount, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  });
});

/// Daftar transaksi yang sudah difilter sesuai periode aktif
/// ([periodFilterProvider]), terbaru lebih dulu. Dipakai di layar Transaksi.
final filteredTransactionsProvider = Provider<List<LedgerEntry>>((ref) {
  final transactions = ref.watch(transactionsStreamProvider).value ?? [];
  final filter = ref.watch(periodFilterProvider);
  final query = ref.watch(txSearchQueryProvider).trim().toLowerCase();
  final typeFilter = ref.watch(txTypeFilterProvider);
  final accountFilter = ref.watch(txAccountFilterProvider);
  final categoryFilter = ref.watch(txCategoryFilterProvider);
  final accountNames = {
    for (final a in ref.watch(accountsStreamProvider).value ?? [])
      a.id: a.name.toLowerCase(),
  };
  final categoryNames = {
    for (final c in [
      ...ref.watch(expenseCategoriesProvider).value ?? [],
      ...ref.watch(incomeCategoriesProvider).value ?? [],
    ])
      c.id: c.name.toLowerCase(),
  };

  final details = ref.watch(transactionDetailsMapProvider);

  return transactions.where((tx) {
    if (filter.type != PeriodType.all &&
        (tx.date.isBefore(filter.start) ||
            !tx.date.isBefore(filter.endExclusive))) {
      return false;
    }
    if (typeFilter != null && tx.type != typeFilter) return false;
    if (accountFilter != null &&
        tx.accountId != accountFilter &&
        tx.toAccountId != accountFilter) {
      return false;
    }
    if (categoryFilter != null && tx.categoryId != categoryFilter) return false;
    if (query.isNotEmpty) {
      final d = details[tx.id];
      final haystack = '${tx.note} ${categoryNames[tx.categoryId] ?? ''} '
              '${accountNames[tx.accountId] ?? ''} ${tx.amount.toStringAsFixed(0)} '
              '${d?.title ?? ''} ${d?.subtitle ?? ''} ${d?.merchant ?? ''} '
              '${d?.fromName ?? ''} ${d?.externalId ?? ''} ${d?.referenceNumber ?? ''}'
          .toLowerCase();
      if (!haystack.contains(query)) return false;
    }
    return true;
  }).toList();
});

/// Total pemasukan pada periode yang sedang difilter di layar Transaksi,
/// dikonversi ke IDR lintas mata uang.
final filteredIncomeProvider = Provider<double>((ref) {
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;

  return ref
      .watch(filteredTransactionsProvider)
      .where((tx) => tx.type == 'income')
      .fold<double>(0, (sum, tx) {
    final currency = currencyMap[tx.accountId] ?? AppConstants.currencyIdr;
    return sum +
        convertToIdr(amount: tx.amount, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  });
});

/// Total pengeluaran pada periode yang sedang difilter di layar Transaksi,
/// dikonversi ke IDR lintas mata uang.
final filteredExpenseProvider = Provider<double>((ref) {
  final currencyMap = ref.watch(_accountCurrencyMapProvider);
  final usdToIdrRate = ref.watch(exchangeRateProvider).rate;

  return ref
      .watch(filteredTransactionsProvider)
      .where((tx) => tx.type == 'expense')
      .fold<double>(0, (sum, tx) {
    final currency = currencyMap[tx.accountId] ?? AppConstants.currencyIdr;
    return sum +
        convertToIdr(amount: tx.amount, currencyCode: currency, usdToIdrRate: usdToIdrRate);
  });
});
