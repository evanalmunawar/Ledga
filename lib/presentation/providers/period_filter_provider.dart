import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Jenis rentang waktu yang bisa dipilih pengguna untuk memfilter transaksi.
enum PeriodType { day, week, month, year, all }

/// Merepresentasikan satu rentang filter periode yang sedang aktif.
///
/// [anchor] adalah tanggal acuan (mis. hari yang sedang dilihat), dari situ
/// rentang [start]..[end] dihitung sesuai [type].
class PeriodFilter {
  final PeriodType type;
  final DateTime anchor;

  const PeriodFilter({required this.type, required this.anchor});

  factory PeriodFilter.initial() =>
      PeriodFilter(type: PeriodType.month, anchor: DateTime.now());

  DateTime get start {
    switch (type) {
      case PeriodType.day:
        return DateTime(anchor.year, anchor.month, anchor.day);
      case PeriodType.week:
        // Minggu dimulai hari Senin, mengikuti konvensi kalender Indonesia.
        final weekday = anchor.weekday; // 1 = Senin .. 7 = Minggu
        final startOfWeek = anchor.subtract(Duration(days: weekday - 1));
        return DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
      case PeriodType.month:
        return DateTime(anchor.year, anchor.month, 1);
      case PeriodType.year:
        return DateTime(anchor.year, 1, 1);
      case PeriodType.all:
        return DateTime(2000);
    }
  }

  /// Akhir rentang (eksklusif) -- tepat di awal periode berikutnya.
  DateTime get endExclusive {
    switch (type) {
      case PeriodType.day:
        return start.add(const Duration(days: 1));
      case PeriodType.week:
        return start.add(const Duration(days: 7));
      case PeriodType.month:
        return DateTime(anchor.year, anchor.month + 1, 1);
      case PeriodType.year:
        return DateTime(anchor.year + 1, 1, 1);
      case PeriodType.all:
        return DateTime(2100);
    }
  }

  PeriodFilter shift(int amount) {
    switch (type) {
      case PeriodType.day:
        return PeriodFilter(
          type: type,
          anchor: anchor.add(Duration(days: amount)),
        );
      case PeriodType.week:
        return PeriodFilter(
          type: type,
          anchor: anchor.add(Duration(days: 7 * amount)),
        );
      case PeriodType.month:
        return PeriodFilter(
          type: type,
          anchor: DateTime(anchor.year, anchor.month + amount, 1),
        );
      case PeriodType.year:
        return PeriodFilter(
          type: type,
          anchor: DateTime(anchor.year + amount, anchor.month, 1),
        );
      case PeriodType.all:
        return this;
    }
  }

  PeriodFilter copyWithType(PeriodType newType) {
    return PeriodFilter(type: newType, anchor: DateTime.now());
  }
}

/// Filter periode yang sedang aktif di layar Transaksi.
class PeriodFilterNotifier extends StateNotifier<PeriodFilter> {
  PeriodFilterNotifier() : super(PeriodFilter.initial());

  void setType(PeriodType type) => state = state.copyWithType(type);

  void goToPrevious() => state = state.shift(-1);

  void goToNext() => state = state.shift(1);

  void goToToday() => state = PeriodFilter(type: state.type, anchor: DateTime.now());
}

final periodFilterProvider =
    StateNotifierProvider<PeriodFilterNotifier, PeriodFilter>((ref) {
  return PeriodFilterNotifier();
});
