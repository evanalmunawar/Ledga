/// Ringkasan kondisi sebuah holding, dihitung dari seluruh lot belinya.
///
/// Bukan representasi langsung dari tabel database, melainkan hasil
/// kalkulasi yang dipakai untuk ditampilkan di UI (kartu holding, dsb).
class HoldingSummary {
  final String holdingId;
  final String assetName;
  final String assetType;
  final String unit;
  final String currency;

  /// Total kuantitas yang masih dipegang saat ini (setelah dikurangi jual).
  final double currentQuantity;

  /// Harga rata-rata beli per unit dari kuantitas yang masih dipegang.
  final double averageCost;

  /// Total modal yang masih tertanam (currentQuantity * averageCost).
  final double totalCost;

  /// Harga pasar terakhir yang dicatat manual oleh pengguna, jika ada.
  final double? latestMarketPrice;

  const HoldingSummary({
    required this.holdingId,
    required this.assetName,
    required this.assetType,
    required this.unit,
    required this.currency,
    required this.currentQuantity,
    required this.averageCost,
    required this.totalCost,
    this.latestMarketPrice,
  });

  /// Nilai pasar saat ini (currentQuantity * latestMarketPrice), atau null
  /// jika belum ada valuasi yang dicatat.
  double? get currentMarketValue {
    if (latestMarketPrice == null) return null;
    return currentQuantity * latestMarketPrice!;
  }

  /// Selisih untung/rugi (nilai pasar - modal), atau null jika belum ada valuasi.
  double? get unrealizedGain {
    final marketValue = currentMarketValue;
    if (marketValue == null) return null;
    return marketValue - totalCost;
  }

  /// Persentase untung/rugi relatif terhadap modal, atau null jika belum ada valuasi.
  double? get unrealizedGainPercent {
    final gain = unrealizedGain;
    if (gain == null || totalCost == 0) return null;
    return (gain / totalCost) * 100;
  }
}
