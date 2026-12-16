/// Satu titik riwayat kekayaan bersih.
class NetWorthPoint {
  final DateTime day;
  final double netWorth;
  const NetWorthPoint(this.day, this.netWorth);
}

/// Titik untuk grafik tren dari snapshot harian ([snapshots] urut naik).
///
/// Jika data mencakup 2 bulan atau lebih: satu titik per bulan (snapshot
/// terakhir bulan itu), maksimal 12 bulan terakhir. Jika belum: titik
/// harian, maksimal 60 terakhir, supaya grafik sudah berguna di minggu
/// pertama pemakaian.
List<NetWorthPoint> netWorthChartPoints(List<NetWorthPoint> snapshots) {
  if (snapshots.isEmpty) return const [];
  final months = <String>{
    for (final s in snapshots) '${s.day.year}-${s.day.month}',
  };
  if (months.length < 2) {
    return snapshots.length <= 60
        ? snapshots
        : snapshots.sublist(snapshots.length - 60);
  }
  final lastPerMonth = <String, NetWorthPoint>{};
  for (final s in snapshots) {
    lastPerMonth['${s.day.year}-${s.day.month}'] = s; // yang terakhir menimpa
  }
  final points = lastPerMonth.values.toList();
  return points.length <= 12 ? points : points.sublist(points.length - 12);
}

/// Selisih nilai terakhir terhadap titik pertama (null jika < 2 titik).
double? netWorthChange(List<NetWorthPoint> points) {
  if (points.length < 2) return null;
  return points.last.netWorth - points.first.netWorth;
}

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDayKey(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}
