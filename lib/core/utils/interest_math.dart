/// Frekuensi pencairan bunga.
const interestFrequencyLabels = {
  'daily': 'Harian',
  'monthly': 'Bulanan',
  'yearly': 'Tahunan',
};

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Awal periode berikutnya setelah [cursor] (periode = [cursor, boundary)).
/// Harian: besok. Bulanan: tanggal 1 bulan depan. Tahunan: 1 Januari tahun depan.
DateTime nextInterestBoundary(DateTime cursor, String frequency) {
  switch (frequency) {
    case 'daily':
      return DateTime(cursor.year, cursor.month, cursor.day + 1);
    case 'yearly':
      return DateTime(cursor.year + 1, 1, 1);
    default:
      return DateTime(cursor.year, cursor.month + 1, 1);
  }
}

/// Bunga kotor selama periode [start, end): saldo awal tiap hari dikalikan
/// bunga per tahun dibagi 365. Saldo nol atau negatif tidak berbunga.
/// [openingBalance] dipanggil dengan hari-hari yang naik berurutan.
double interestForPeriod({
  required DateTime start,
  required DateTime end,
  required double ratePercent,
  required double Function(DateTime day) openingBalance,
}) {
  var total = 0.0;
  for (var d = dateOnly(start);
      d.isBefore(end);
      d = DateTime(d.year, d.month, d.day + 1)) {
    final balance = openingBalance(d);
    if (balance > 0) total += balance * ratePercent / 100 / 365;
  }
  return total;
}

/// Bunga bersih selama periode [start, end), dihitung per hari.
///
/// Pajak [taxPercent] hanya dipotong dari bunga hari-hari saat saldo awal
/// hari itu lebih besar dari [taxFreeUpTo] (null = semua saldo kena pajak).
double netInterestForPeriod({
  required DateTime start,
  required DateTime end,
  required double ratePercent,
  double taxPercent = 0,
  double? taxFreeUpTo,
  required double Function(DateTime day) openingBalance,
}) {
  var total = 0.0;
  for (var d = dateOnly(start);
      d.isBefore(end);
      d = DateTime(d.year, d.month, d.day + 1)) {
    final balance = openingBalance(d);
    if (balance <= 0) continue;
    final day = balance * ratePercent / 100 / 365;
    final taxed = taxPercent > 0 && (taxFreeUpTo == null || balance > taxFreeUpTo);
    total += taxed ? day * (1 - taxPercent / 100) : day;
  }
  return total;
}

/// Pembulatan sesuai mata uang: rupiah penuh untuk IDR, 2 desimal lainnya.
double roundForCurrency(double value, String currency) {
  if (currency == 'IDR') return value.roundToDouble();
  return (value * 100).round() / 100;
}
