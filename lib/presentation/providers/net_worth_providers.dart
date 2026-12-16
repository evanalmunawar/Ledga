import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/currency_converter.dart';
import '../../core/utils/net_worth_math.dart';
import 'data_providers.dart';
import 'exchange_rate_provider.dart';
import 'finance_providers.dart';
import 'investment_providers.dart';
import 'repository_providers.dart';

/// Rincian kekayaan bersih (semua dalam IDR).
class NetWorth {
  /// Saldo seluruh dompet/Kantong/kas.
  final double wallets;

  /// Nilai pasar holding (atau modal jika belum ada valuasi) + saldo RDN.
  final double investments;

  /// Sisa piutang: uang orang lain yang belum dikembalikan ke kamu.
  final double receivables;

  /// Sisa utang yang masih harus dibayar.
  final double debts;

  /// False selama masih ada data yang belum selesai dimuat; angkanya belum
  /// boleh dicatat sebagai snapshot.
  final bool complete;

  const NetWorth({
    this.wallets = 0,
    this.investments = 0,
    this.receivables = 0,
    this.debts = 0,
    this.complete = false,
  });

  double get assets => wallets + investments + receivables;
  double get net => assets - debts;
}

final netWorthProvider = Provider<NetWorth>((ref) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  final transactionsAsync = ref.watch(transactionsStreamProvider);
  final holdingsAsync = ref.watch(allHoldingsStreamProvider);
  final investmentAccountsAsync = ref.watch(investmentAccountsStreamProvider);
  final debtsAsync = ref.watch(debtsStreamProvider);
  final paymentsAsync = ref.watch(allDebtPaymentsProvider);
  final rate = ref.watch(exchangeRateProvider).rate;

  var complete = accountsAsync.hasValue &&
      transactionsAsync.hasValue &&
      holdingsAsync.hasValue &&
      investmentAccountsAsync.hasValue &&
      debtsAsync.hasValue &&
      paymentsAsync.hasValue;

  final wallets = ref.watch(totalBalanceProvider);

  var investments = 0.0;
  final activeInvestmentIds = <String>{};
  for (final account in investmentAccountsAsync.value ?? <InvestmentAccount>[]) {
    activeInvestmentIds.add(account.id);
    // Saldo kas RDN dianggap dalam rupiah.
    investments += ref.watch(investmentCashBalanceProvider(account.id));
  }
  for (final holding in holdingsAsync.value ?? <Holding>[]) {
    if (!activeInvestmentIds.contains(holding.investmentAccountId)) continue;
    final summary = ref.watch(holdingSummaryProvider(holding));
    final value = summary.value;
    if (value == null) {
      complete = false;
      continue;
    }
    investments += convertToIdr(
      amount: value.currentMarketValue ?? value.totalCost,
      currencyCode: value.currency,
      usdToIdrRate: rate,
    );
  }

  final paidByDebt = <String, double>{};
  for (final p in paymentsAsync.value ?? <DebtPayment>[]) {
    paidByDebt[p.debtId] = (paidByDebt[p.debtId] ?? 0) + p.amount;
  }
  var receivables = 0.0;
  var debts = 0.0;
  for (final d in debtsAsync.value ?? <Debt>[]) {
    final remaining = summaryForDebt(d, paidByDebt[d.id] ?? 0).remaining;
    if (d.direction == 'owed_to_me') {
      receivables += remaining;
    } else {
      debts += remaining;
    }
  }

  return NetWorth(
    wallets: wallets,
    investments: investments,
    receivables: receivables,
    debts: debts,
    complete: complete,
  );
});

final netWorthSnapshotsProvider = StreamProvider<List<NetWorthPoint>>((ref) {
  return ref.watch(netWorthRepositoryProvider).watchAll().map(
        (rows) => [
          for (final r in rows) NetWorthPoint(parseDayKey(r.day), r.netWorth),
        ],
      );
});
