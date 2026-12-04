import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../data/models/holding_summary.dart';
import '../../data/repositories/holding_repository.dart';
import '../../data/repositories/investment_account_repository.dart';
import 'repository_providers.dart';

/// Stream semua akun investasi aktif.
final investmentAccountsStreamProvider =
    StreamProvider<List<InvestmentAccount>>((ref) {
  return ref.watch(investmentAccountRepositoryProvider).watchAllAccounts();
});

/// Stream semua holding (lintas akun investasi).
final allHoldingsStreamProvider = StreamProvider<List<Holding>>((ref) {
  return ref.watch(holdingRepositoryProvider).watchAllHoldings();
});

/// Stream holding milik satu akun investasi tertentu.
final holdingsByAccountProvider =
    StreamProvider.family<List<Holding>, String>((ref, investmentAccountId) {
  return ref
      .watch(holdingRepositoryProvider)
      .watchHoldingsByAccount(investmentAccountId);
});

/// Stream lot (beli/jual) milik satu holding, urut dari yang terlama.
final lotsForHoldingProvider =
    StreamProvider.family<List<InvestmentLot>, String>((ref, holdingId) {
  return ref.watch(holdingRepositoryProvider).watchLotsForHolding(holdingId);
});

/// Stream riwayat valuasi milik satu holding, terbaru lebih dulu.
final valuationHistoryProvider =
    StreamProvider.family<List<ValuationSnapshot>, String>((ref, holdingId) {
  return ref.watch(holdingRepositoryProvider).watchValuationHistory(holdingId);
});

/// Stream riwayat dividen milik satu holding, terbaru lebih dulu.
final dividendsForHoldingProvider =
    StreamProvider.family<List<Dividend>, String>((ref, holdingId) {
  return ref.watch(holdingRepositoryProvider).watchDividendsForHolding(holdingId);
});

/// Ringkasan (kuantitas, average cost, nilai pasar) untuk satu holding.
///
/// Reaktif penuh: watch langsung ke stream lot dan stream valuasi holding
/// ini, sehingga average cost otomatis terhitung ulang setiap kali ada
/// lot baru ditambahkan/dihapus atau valuasi baru dicatat -- tanpa perlu
/// reload manual.
final holdingSummaryProvider =
    Provider.family<AsyncValue<HoldingSummary>, Holding>((ref, holding) {
  final lotsAsync = ref.watch(lotsForHoldingProvider(holding.id));
  final valuationsAsync = ref.watch(valuationHistoryProvider(holding.id));

  if (lotsAsync.isLoading || valuationsAsync.isLoading) {
    return const AsyncValue.loading();
  }
  if (lotsAsync.hasError) {
    return AsyncValue.error(lotsAsync.error!, lotsAsync.stackTrace!);
  }
  if (valuationsAsync.hasError) {
    return AsyncValue.error(valuationsAsync.error!, valuationsAsync.stackTrace!);
  }

  final lots = lotsAsync.value ?? [];
  final valuations = valuationsAsync.value ?? [];
  final latestMarketPrice = valuations.isNotEmpty ? valuations.first.pricePerUnit : null;

  final summary = computeHoldingSummary(
    holding: holding,
    lots: lots,
    latestMarketPrice: latestMarketPrice,
  );
  return AsyncValue.data(summary);
});

/// Stream pergerakan kas (transfer, beli, jual, dividen) pada satu akun investasi.
final cashFlowsForAccountProvider =
    StreamProvider.family<List<InvestmentCashFlow>, String>((ref, investmentAccountId) {
  return ref
      .watch(investmentAccountRepositoryProvider)
      .watchCashFlows(investmentAccountId);
});

/// Saldo kas (RDN) saat ini untuk satu akun investasi. Reaktif terhadap
/// seluruh pergerakan kas (transfer, beli, jual, dividen cair).
final investmentCashBalanceProvider = Provider.family<double, String>((ref, investmentAccountId) {
  final cashFlows = ref.watch(cashFlowsForAccountProvider(investmentAccountId)).value ?? [];
  return computeCashBalance(cashFlows);
});

/// Stream seluruh dividen yang belum cair (status "akan datang"), lintas
/// semua holding. Dipakai oleh pengecekan jatuh tempo saat aplikasi dibuka.
final unpaidDividendsProvider = StreamProvider<List<Dividend>>((ref) {
  return ref.watch(holdingRepositoryProvider).watchUnpaidDividends();
});
