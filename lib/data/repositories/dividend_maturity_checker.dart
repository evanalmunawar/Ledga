import '../../core/database/app_database.dart';
import 'holding_repository.dart';

/// Mengecek seluruh dividen yang masih berstatus "akan datang" (belum cair)
/// dan menandainya cair otomatis jika tanggalnya sudah tiba atau terlewat.
///
/// Dipanggil sekali setiap kali aplikasi dibuka (lihat `main.dart`), sesuai
/// keputusan bahwa dividen terjadwal dicek kematangannya saat app dibuka,
/// bukan lewat background job terus-menerus (karena ini aplikasi offline
/// tanpa server yang bisa menjadwalkan push notification).
class DividendMaturityChecker {
  final AppDatabase _db;
  final HoldingRepository _holdingRepo;

  DividendMaturityChecker(this._db, this._holdingRepo);

  Future<void> checkAndMarkMaturedDividends() async {
    final unpaidDividends = await (_db.select(_db.dividends)
          ..where((d) => d.isPaid.equals(false)))
        .get();

    final now = DateTime.now();

    for (final dividend in unpaidDividends) {
      if (!dividend.date.isAfter(now)) {
        final holding = await (_db.select(_db.holdings)
              ..where((h) => h.id.equals(dividend.holdingId)))
            .getSingleOrNull();

        if (holding != null) {
          await _holdingRepo.markDividendAsPaid(dividend, holding.investmentAccountId);
        }
      }
    }
  }
}
