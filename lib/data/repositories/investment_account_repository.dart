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

  /// Menghapus akun investasi secara permanen beserta seluruh holding,
  /// lot, valuasi, dan dividen yang terkait dengannya.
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

      await (_db.delete(_db.holdings)
            ..where((h) => h.investmentAccountId.equals(investmentAccountId)))
          .go();
      await (_db.delete(_db.investmentAccounts)
            ..where((a) => a.id.equals(investmentAccountId)))
          .go();
    });
  }
}
