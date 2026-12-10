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

  /// Menambahkan satu lot beli atau jual ke sebuah holding, sekaligus
  /// mencatat pergerakan kas yang sesuai pada akun investasi pemiliknya:
  /// BELI mengurangi saldo kas sejumlah (quantity * pricePerUnit) + fee,
  /// JUAL menambah saldo kas sejumlah (quantity * pricePerUnit) - fee.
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
  }) async {
    final lotId = _uuid.v4();
    final effectiveDate = date ?? DateTime.now();

    final holding =
        await (_db.select(_db.holdings)..where((h) => h.id.equals(holdingId)))
            .getSingle();

    await _db.transaction(() async {
      await _db.into(_db.investmentLots).insert(
            InvestmentLotsCompanion.insert(
              id: lotId,
              holdingId: holdingId,
              lotType: lotType,
              quantity: quantity,
              pricePerUnit: pricePerUnit,
              fee: Value(fee),
              date: Value(effectiveDate),
              note: Value(note),
            ),
          );

      final grossAmount = quantity * pricePerUnit;
      // BELI: kas berkurang sebesar harga + biaya.
      // JUAL: kas bertambah sebesar harga - biaya.
      final cashAmount = lotType == 'buy' ? grossAmount + fee : grossAmount - fee;

      await _db.into(_db.investmentCashFlows).insert(
            InvestmentCashFlowsCompanion.insert(
              id: _uuid.v4(),
              investmentAccountId: holding.investmentAccountId,
              flowType: lotType == 'buy' ? 'buy' : 'sell',
              amount: cashAmount,
              relatedLotId: Value(lotId),
              date: Value(effectiveDate),
            ),
          );
    });
  }

  Stream<List<InvestmentLot>> watchLotsForHolding(String holdingId) {
    return (_db.select(_db.investmentLots)
          ..where((l) => l.holdingId.equals(holdingId))
          ..orderBy([(l) => OrderingTerm.asc(l.date)]))
        .watch();
  }

  Future<void> deleteLot(String lotId) async {
    await _db.transaction(() async {
      await (_db.delete(_db.investmentCashFlows)
            ..where((cf) => cf.relatedLotId.equals(lotId)))
          .go();
      await (_db.delete(_db.investmentLots)..where((l) => l.id.equals(lotId))).go();
    });
  }

  /// Menghitung ringkasan sebuah holding (kuantitas tersisa, average cost,
  /// total modal) dari seluruh lotnya memakai metode FIFO: lot beli
  /// tertua dianggap terjual lebih dulu saat ada lot jual.
  ///
  /// Dipertahankan sebagai versi sekali-hitung (non-reaktif) untuk
  /// pemakaian di luar widget tree (mis. validasi sebelum menyimpan lot
  /// baru). Untuk UI yang perlu reaktif terhadap perubahan lot/valuasi,
  /// gunakan [computeHoldingSummary] bersama provider yang mengamati
  /// [watchLotsForHolding] dan [watchValuationHistory] secara langsung.
  Future<HoldingSummary> getHoldingSummary(Holding holding) async {
    final lots = await (_db.select(_db.investmentLots)
          ..where((l) => l.holdingId.equals(holding.id))
          ..orderBy([(l) => OrderingTerm.asc(l.date)]))
        .get();
    final latestValuation = await (_db.select(_db.valuationSnapshots)
          ..where((v) => v.holdingId.equals(holding.id))
          ..orderBy([(v) => OrderingTerm.desc(v.date)])
          ..limit(1))
        .getSingleOrNull();

    return computeHoldingSummary(
      holding: holding,
      lots: lots,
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

  /// Mencatat dividen per lembar/unit. [quantityAtRecord] adalah kuantitas
  /// yang dipegang saat ini (dipakai sebagai snapshot untuk menghitung
  /// total dividen = amountPerShare * quantityAtRecord).
  ///
  /// Jika [date] hari ini atau sudah lewat, dividen langsung ditandai cair
  /// DAN pergerakan kasnya langsung dicatat saat itu juga (saldo RDN
  /// langsung bertambah, tanpa menunggu aplikasi dibuka ulang).
  ///
  /// Jika [date] di masa depan, dividen dicatat dengan isPaid = false
  /// (belum cair, belum masuk ke saldo kas akun investasi) sampai nanti
  /// dicek ulang oleh [DividendMaturityChecker] dan ditandai cair otomatis
  /// begitu tanggalnya tiba.
  Future<void> addDividend({
    required String holdingId,
    required double amountPerShare,
    required double quantityAtRecord,
    DateTime? date,
    String note = '',
  }) async {
    final effectiveDate = date ?? DateTime.now();
    final isPaid = !effectiveDate.isAfter(DateTime.now());
    final dividendId = _uuid.v4();

    final holding =
        await (_db.select(_db.holdings)..where((h) => h.id.equals(holdingId)))
            .getSingle();

    await _db.transaction(() async {
      await _db.into(_db.dividends).insert(
            DividendsCompanion.insert(
              id: dividendId,
              holdingId: holdingId,
              amountPerShare: amountPerShare,
              quantityAtRecord: quantityAtRecord,
              date: Value(effectiveDate),
              isPaid: Value(isPaid),
              note: Value(note),
            ),
          );

      // Jika sudah lunas saat dicatat (bukan dividen terjadwal ke masa
      // depan), catat pergerakan kasnya sekarang juga -- jangan menunggu
      // DividendMaturityChecker yang baru jalan lagi saat app dibuka ulang.
      if (isPaid) {
        final totalAmount = amountPerShare * quantityAtRecord;
        await _db.into(_db.investmentCashFlows).insert(
              InvestmentCashFlowsCompanion.insert(
                id: _uuid.v4(),
                investmentAccountId: holding.investmentAccountId,
                flowType: 'dividend',
                amount: totalAmount,
                relatedDividendId: Value(dividendId),
                date: Value(effectiveDate),
              ),
            );
      }
    });
  }

  Stream<List<Dividend>> watchDividendsForHolding(String holdingId) {
    return (_db.select(_db.dividends)
          ..where((d) => d.holdingId.equals(holdingId))
          ..orderBy([(d) => OrderingTerm.desc(d.date)]))
        .watch();
  }

  /// Stream seluruh dividen yang belum cair (isPaid = false), lintas semua
  /// holding. Dipakai oleh [DividendMaturityChecker] untuk mendeteksi mana
  /// yang tanggalnya sudah tiba dan perlu ditandai cair.
  Stream<List<Dividend>> watchUnpaidDividends() {
    return (_db.select(_db.dividends)..where((d) => d.isPaid.equals(false))).watch();
  }

  /// Menandai sebuah dividen sebagai sudah cair dan mencatat pergerakan
  /// kas masuk ke akun investasi terkait. Dipanggil otomatis saat tanggal
  /// dividen terjadwal sudah tiba.
  Future<void> markDividendAsPaid(Dividend dividend, String investmentAccountId) async {
    await _db.transaction(() async {
      await (_db.update(_db.dividends)..where((d) => d.id.equals(dividend.id)))
          .write(const DividendsCompanion(isPaid: Value(true)));

      final totalAmount = dividend.amountPerShare * dividend.quantityAtRecord;
      await _db.into(_db.investmentCashFlows).insert(
            InvestmentCashFlowsCompanion.insert(
              id: _uuid.v4(),
              investmentAccountId: investmentAccountId,
              flowType: 'dividend',
              amount: totalAmount,
              relatedDividendId: Value(dividend.id),
              date: Value(dividend.date),
            ),
          );
    });
  }

  Future<void> archiveHolding(String holdingId) {
    return (_db.update(_db.holdings)..where((h) => h.id.equals(holdingId)))
        .write(const HoldingsCompanion(isArchived: Value(true)));
  }

  Future<void> deleteHoldingPermanently(String holdingId) async {
    await _db.transaction(() async {
      final lots = await (_db.select(_db.investmentLots)
            ..where((l) => l.holdingId.equals(holdingId)))
          .get();
      final dividendsList = await (_db.select(_db.dividends)
            ..where((d) => d.holdingId.equals(holdingId)))
          .get();

      // Hapus seluruh pergerakan kas yang tertaut ke lot/dividen holding
      // ini, supaya saldo akun investasi tetap konsisten setelah holding
      // dihapus.
      for (final lot in lots) {
        await (_db.delete(_db.investmentCashFlows)
              ..where((cf) => cf.relatedLotId.equals(lot.id)))
            .go();
      }
      for (final dividend in dividendsList) {
        await (_db.delete(_db.investmentCashFlows)
              ..where((cf) => cf.relatedDividendId.equals(dividend.id)))
            .go();
      }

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

/// Fungsi murni untuk menghitung [HoldingSummary] dari [holding] dan daftar
/// [lots]-nya memakai metode FIFO, ditambah [latestMarketPrice] jika ada.
///
/// Dipisah dari [HoldingRepository] (tidak mengakses database sama sekali)
/// supaya bisa dipakai langsung di dalam provider yang sudah reaktif
/// terhadap stream lot/valuasi, tanpa perlu query ulang ke database --
/// inilah yang membuat average cost ter-update otomatis begitu ada lot
/// baru, alih-alih hanya dihitung sekali saat provider pertama dibuat.
HoldingSummary computeHoldingSummary({
  required Holding holding,
  required List<InvestmentLot> lots,
  double? latestMarketPrice,
}) {
  final sortedLots = [...lots]..sort((a, b) => a.date.compareTo(b.date));

  final buyQueue = <_BuyLotRemainder>[];

  for (final lot in sortedLots) {
    if (lot.lotType == 'buy') {
      // Biaya transaksi (fee) ikut menambah modal efektif per lot, sesuai
      // konvensi broker (mis. "Net Amount" di Stockbit = harga + fee):
      // average cost per unit jadi sedikit lebih tinggi dari harga beli
      // mentahnya, karena biaya itu nyata-nyata menambah pengeluaran
      // untuk mendapatkan unit tersebut.
      final effectivePricePerUnit = lot.quantity > 0
          ? lot.pricePerUnit + (lot.fee / lot.quantity)
          : lot.pricePerUnit;
      buyQueue.add(_BuyLotRemainder(
        remainingQuantity: lot.quantity,
        pricePerUnit: effectivePricePerUnit,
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

  return HoldingSummary(
    holdingId: holding.id,
    assetName: holding.assetName,
    assetType: holding.assetType,
    unit: holding.unit,
    currency: holding.currency,
    currentQuantity: currentQuantity,
    averageCost: averageCost,
    totalCost: totalCost,
    latestMarketPrice: latestMarketPrice,
  );
}
