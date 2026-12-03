import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../models/holding_summary.dart';

const _uuid = Uuid();

/// Lapisan akses data untuk holding investasi, lot pembelian/penjualan,
/// snapshot valuasi, dan dividen.
class HoldingRepository {
  final AppDatabase _db;

  HoldingRepository(this._db);

  Stream<List<Holding>> watchHoldingsByAccount(String investmentAccountId) {
    return (_db.select(_db.holdings)
          ..where((h) =>
              h.investmentAccountId.equals(investmentAccountId) &
              h.isArchived.equals(false)))
        .watch();
  }

  Stream<List<Holding>> watchAllHoldings() {
    return (_db.select(_db.holdings)..where((h) => h.isArchived.equals(false)))
        .watch();
  }

  /// Mencari holding yang sudah ada untuk kombinasi akun investasi + jenis
  /// aset + nama aset tertentu (pencocokan nama tidak case-sensitive dan
  /// mengabaikan spasi berlebih), atau null jika belum ada.
  ///
  /// Dipakai saat mencatat pembelian baru: jika holding yang sama sudah
  /// ada, pembelian baru ditambahkan sebagai lot baru ke holding itu
  /// (sehingga average cost terupdate), bukan membuat holding duplikat.
  Future<Holding?> findExistingHolding({
    required String investmentAccountId,
    required String assetType,
    required String assetName,
  }) async {
    final normalizedTarget = assetName.trim().toLowerCase();
    final candidates = await (_db.select(_db.holdings)
          ..where((h) =>
              h.investmentAccountId.equals(investmentAccountId) &
              h.assetType.equals(assetType) &
              h.isArchived.equals(false)))
        .get();

    for (final holding in candidates) {
      if (holding.assetName.trim().toLowerCase() == normalizedTarget) {
        return holding;
      }
    }
    return null;
  }

  Future<Holding> createHolding({
    required String investmentAccountId,
    required String assetType,
    required String assetName,
    required String unit,
    required String currency,
  }) async {
    final id = _uuid.v4();
    await _db.into(_db.holdings).insert(
          HoldingsCompanion.insert(
            id: id,
            investmentAccountId: investmentAccountId,
            assetType: assetType,
            assetName: assetName,
            unit: Value(unit),
            currency: Value(currency),
          ),
        );
    return (_db.select(_db.holdings)..where((h) => h.id.equals(id))).getSingle();
  }

  /// Menambahkan satu lot beli atau jual ke sebuah holding.
  ///
  /// Jika [date] tidak diisi, dipakai waktu saat ini (sesuai aturan: lot
  /// dan harga wajib diisi, tapi tanggal pembelian bersifat opsional dan
  /// default ke hari pencatatan dibuat).
  Future<void> addLot({
    required String holdingId,
    required String lotType,
    required double quantity,
    required double pricePerUnit,
    double fee = 0,
    DateTime? date,
    String note = '',
  }) {
    return _db.into(_db.investmentLots).insert(
          InvestmentLotsCompanion.insert(
            id: _uuid.v4(),
            holdingId: holdingId,
            lotType: lotType,
            quantity: quantity,
            pricePerUnit: pricePerUnit,
            fee: Value(fee),
            date: Value(date ?? DateTime.now()),
            note: Value(note),
          ),
        );
  }

  Stream<List<InvestmentLot>> watchLotsForHolding(String holdingId) {
    return (_db.select(_db.investmentLots)
          ..where((l) => l.holdingId.equals(holdingId))
          ..orderBy([(l) => OrderingTerm.asc(l.date)]))
        .watch();
  }

  Future<void> deleteLot(String lotId) {
    return (_db.delete(_db.investmentLots)..where((l) => l.id.equals(lotId))).go();
  }

  /// Menghitung ringkasan sebuah holding (kuantitas tersisa, average cost,
  /// total modal) dari seluruh lotnya memakai metode FIFO: lot beli
  /// tertua dianggap terjual lebih dulu saat ada lot jual.
  Future<HoldingSummary> getHoldingSummary(Holding holding) async {
    final lots = await (_db.select(_db.investmentLots)
          ..where((l) => l.holdingId.equals(holding.id))
          ..orderBy([(l) => OrderingTerm.asc(l.date)]))
        .get();

    // Antrian lot beli yang tersisa (FIFO): setiap elemen adalah
    // (kuantitas tersisa, harga beli per unit).
    final buyQueue = <_BuyLotRemainder>[];

    for (final lot in lots) {
      if (lot.lotType == 'buy') {
        buyQueue.add(_BuyLotRemainder(
          remainingQuantity: lot.quantity,
          pricePerUnit: lot.pricePerUnit,
        ));
      } else if (lot.lotType == 'sell') {
        var toSell = lot.quantity;
        while (toSell > 0 && buyQueue.isNotEmpty) {
          final oldest = buyQueue.first;
          if (oldest.remainingQuantity <= toSell) {
            toSell -= oldest.remainingQuantity;
            buyQueue.removeAt(0);
          } else {
            oldest.remainingQuantity -= toSell;
            toSell = 0;
          }
        }
      }
    }

    final currentQuantity =
        buyQueue.fold<double>(0, (sum, lot) => sum + lot.remainingQuantity);
    final totalCost = buyQueue.fold<double>(
      0,
      (sum, lot) => sum + (lot.remainingQuantity * lot.pricePerUnit),
    );
    final averageCost = currentQuantity > 0 ? totalCost / currentQuantity : 0.0;

    final latestValuation = await (_db.select(_db.valuationSnapshots)
          ..where((v) => v.holdingId.equals(holding.id))
          ..orderBy([(v) => OrderingTerm.desc(v.date)])
          ..limit(1))
        .getSingleOrNull();

    return HoldingSummary(
      holdingId: holding.id,
      assetName: holding.assetName,
      assetType: holding.assetType,
      unit: holding.unit,
      currency: holding.currency,
      currentQuantity: currentQuantity,
      averageCost: averageCost,
      totalCost: totalCost,
      latestMarketPrice: latestValuation?.pricePerUnit,
    );
  }

  Future<void> addValuationSnapshot({
    required String holdingId,
    required double pricePerUnit,
    DateTime? date,
    String note = '',
  }) {
    return _db.into(_db.valuationSnapshots).insert(
          ValuationSnapshotsCompanion.insert(
            id: _uuid.v4(),
            holdingId: holdingId,
            pricePerUnit: pricePerUnit,
            date: Value(date ?? DateTime.now()),
            note: Value(note),
          ),
        );
  }

  Stream<List<ValuationSnapshot>> watchValuationHistory(String holdingId) {
    return (_db.select(_db.valuationSnapshots)
          ..where((v) => v.holdingId.equals(holdingId))
          ..orderBy([(v) => OrderingTerm.desc(v.date)]))
        .watch();
  }

  Future<void> addDividend({
    required String holdingId,
    required double amount,
    DateTime? date,
    String note = '',
  }) {
    return _db.into(_db.dividends).insert(
          DividendsCompanion.insert(
            id: _uuid.v4(),
            holdingId: holdingId,
            amount: amount,
            date: Value(date ?? DateTime.now()),
            note: Value(note),
          ),
        );
  }

  Stream<List<Dividend>> watchDividendsForHolding(String holdingId) {
    return (_db.select(_db.dividends)
          ..where((d) => d.holdingId.equals(holdingId))
          ..orderBy([(d) => OrderingTerm.desc(d.date)]))
        .watch();
  }

  Future<double> getTotalDividends(String holdingId) async {
    final rows = await (_db.select(_db.dividends)
          ..where((d) => d.holdingId.equals(holdingId)))
        .get();
    return rows.fold<double>(0, (sum, d) => sum + d.amount);
  }

  Future<void> archiveHolding(String holdingId) {
    return (_db.update(_db.holdings)..where((h) => h.id.equals(holdingId)))
        .write(const HoldingsCompanion(isArchived: Value(true)));
  }

  Future<void> deleteHoldingPermanently(String holdingId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.investmentLots)
            ..where((l) => l.holdingId.equals(holdingId)))
          .go();
      await (_db.delete(_db.valuationSnapshots)
            ..where((v) => v.holdingId.equals(holdingId)))
          .go();
      await (_db.delete(_db.dividends)..where((d) => d.holdingId.equals(holdingId)))
          .go();
      await (_db.delete(_db.holdings)..where((h) => h.id.equals(holdingId))).go();
    });
  }
}

class _BuyLotRemainder {
  double remainingQuantity;
  final double pricePerUnit;

  _BuyLotRemainder({required this.remainingQuantity, required this.pricePerUnit});
}
