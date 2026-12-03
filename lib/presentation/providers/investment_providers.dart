import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../data/models/holding_summary.dart';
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

/// Ringkasan (kuantitas, average cost, nilai pasar) untuk satu holding.
/// Dihitung ulang otomatis setiap kali ada perubahan pada lot holding ini.
final holdingSummaryProvider =
    FutureProvider.family<HoldingSummary, Holding>((ref, holding) {
  return ref.watch(holdingRepositoryProvider).getHoldingSummary(holding);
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
