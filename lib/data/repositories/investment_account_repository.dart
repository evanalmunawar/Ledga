import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';

const _uuid = Uuid();

/// Lapisan akses data untuk akun investasi (RDN/sekuritas).
class InvestmentAccountRepository {
  final AppDatabase _db;

  InvestmentAccountRepository(this._db);

  Stream<List<InvestmentAccount>> watchAllAccounts() {
    return (_db.select(_db.investmentAccounts)
          ..where((a) => a.isArchived.equals(false))
          ..orderBy([(a) => OrderingTerm.asc(a.createdAt)]))
        .watch();
  }

  Future<void> addAccount({
    required String name,
    String accountHolderName = '',
    String providerName = '',
    String rdnBankName = '',
    String rdnAccountNumber = '',
    int colorValue = 0xFF2047C9,
  }) {
    return _db.into(_db.investmentAccounts).insert(
          InvestmentAccountsCompanion.insert(
            id: _uuid.v4(),
            name: name,
            accountHolderName: Value(accountHolderName),
            providerName: Value(providerName),
            rdnBankName: Value(rdnBankName),
            rdnAccountNumber: Value(rdnAccountNumber),
            colorValue: Value(colorValue),
          ),
        );
  }

  Future<void> updateAccount(InvestmentAccount account) {
    return _db.update(_db.investmentAccounts).replace(account);
  }

  Future<int> countHoldings(String investmentAccountId) async {
    final rows = await (_db.select(_db.holdings)
          ..where((h) => h.investmentAccountId.equals(investmentAccountId)))
        .get();
    return rows.length;
  }

  /// Stream seluruh pergerakan kas (transfer, beli, jual, dividen) pada
  /// sebuah akun investasi, terbaru lebih dulu. Dipakai untuk menghitung
  /// saldo kas akun ini secara reaktif dan menampilkan riwayatnya.
  Stream<List<InvestmentCashFlow>> watchCashFlows(String investmentAccountId) {
    return (_db.select(_db.investmentCashFlows)
          ..where((cf) => cf.investmentAccountId.equals(investmentAccountId))
          ..orderBy([(cf) => OrderingTerm.desc(cf.date)]))
        .watch();
  }

  /// Mencatat transfer dana dari sebuah akun dompet biasa KE akun investasi
  /// ini (menambah saldo kas akun investasi), sekaligus mencatat
  /// pengeluaran yang sesuai pada akun dompet sumbernya.
  Future<void> transferIn({
    required String investmentAccountId,
    required String fromAccountId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    await _db.into(_db.investmentCashFlows).insert(
          InvestmentCashFlowsCompanion.insert(
            id: _uuid.v4(),
            investmentAccountId: investmentAccountId,
            flowType: 'transferIn',
            amount: amount,
            relatedAccountId: Value(fromAccountId),
            date: Value(effectiveDate),
            note: Value(note),
          ),
        );
  }

  /// Mencatat transfer dana DARI akun investasi ini ke sebuah akun dompet
  /// biasa (mengurangi saldo kas akun investasi).
  Future<void> transferOut({
    required String investmentAccountId,
    required String toAccountId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    await _db.into(_db.investmentCashFlows).insert(
          InvestmentCashFlowsCompanion.insert(
            id: _uuid.v4(),
            investmentAccountId: investmentAccountId,
            flowType: 'transferOut',
            amount: amount,
            relatedAccountId: Value(toAccountId),
            date: Value(effectiveDate),
            note: Value(note),
          ),
        );
  }

  /// Mencatat transfer dana antara DUA akun investasi (RDN-ke-RDN): kas
  /// akun [fromInvestmentAccountId] berkurang, kas akun
  /// [toInvestmentAccountId] bertambah. Dicatat sebagai sepasang baris
  /// cash flow (transferOut di sumber, transferIn di tujuan) dalam satu
  /// transaksi atomic, masing-masing saling menunjuk lewat
  /// relatedInvestmentAccountId supaya bisa ditelusuri baliknya.
  Future<void> transferBetweenInvestmentAccounts({
    required String fromInvestmentAccountId,
    required String toInvestmentAccountId,
    required double amount,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    await _db.transaction(() async {
      await _db.into(_db.investmentCashFlows).insert(
            InvestmentCashFlowsCompanion.insert(
              id: _uuid.v4(),
              investmentAccountId: fromInvestmentAccountId,
              flowType: 'transferOut',
              amount: amount,
              relatedInvestmentAccountId: Value(toInvestmentAccountId),
              date: Value(effectiveDate),
              note: Value(note),
            ),
          );
      await _db.into(_db.investmentCashFlows).insert(
            InvestmentCashFlowsCompanion.insert(
              id: _uuid.v4(),
              investmentAccountId: toInvestmentAccountId,
              flowType: 'transferIn',
              amount: amount,
              relatedInvestmentAccountId: Value(fromInvestmentAccountId),
              date: Value(effectiveDate),
              note: Value(note),
            ),
          );
    });
  }

  Future<void> deleteCashFlow(String cashFlowId) {
    return (_db.delete(_db.investmentCashFlows)..where((cf) => cf.id.equals(cashFlowId)))
        .go();
  }

  /// Menghapus akun investasi secara permanen beserta seluruh holding,
  /// lot, valuasi, dividen, dan pergerakan kas yang terkait dengannya.
  Future<void> deleteAccountPermanently(String investmentAccountId) async {
    await _db.transaction(() async {
      final relatedHoldings = await (_db.select(_db.holdings)
            ..where((h) => h.investmentAccountId.equals(investmentAccountId)))
          .get();

      for (final holding in relatedHoldings) {
        await (_db.delete(_db.investmentLots)
              ..where((l) => l.holdingId.equals(holding.id)))
            .go();
        await (_db.delete(_db.valuationSnapshots)
              ..where((v) => v.holdingId.equals(holding.id)))
            .go();
        await (_db.delete(_db.dividends)
              ..where((d) => d.holdingId.equals(holding.id)))
            .go();
      }

      await (_db.delete(_db.investmentCashFlows)
            ..where((cf) => cf.investmentAccountId.equals(investmentAccountId)))
          .go();
      await (_db.delete(_db.holdings)
            ..where((h) => h.investmentAccountId.equals(investmentAccountId)))
          .go();
      await (_db.delete(_db.investmentAccounts)
            ..where((a) => a.id.equals(investmentAccountId)))
          .go();
    });
  }
}

/// Fungsi murni untuk menghitung saldo kas sebuah akun investasi dari
/// seluruh [InvestmentCashFlow]-nya.
///
/// transferIn, sell, dan dividend MENAMBAH saldo; transferOut dan buy
/// MENGURANGI saldo. Dipisah sebagai fungsi murni (bukan query database)
/// supaya bisa dipakai di dalam provider yang reaktif terhadap stream
/// cash flow, konsisten dengan pola [computeHoldingSummary].
double computeCashBalance(List<InvestmentCashFlow> cashFlows) {
  double balance = 0;
  for (final flow in cashFlows) {
    switch (flow.flowType) {
      case 'transferIn':
      case 'sell':
      case 'dividend':
        balance += flow.amount;
        break;
      case 'transferOut':
      case 'buy':
        balance -= flow.amount;
        break;
    }
  }
  return balance;
}
