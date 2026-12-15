import 'dart:math';

/// Cicilan per bulan untuk pinjaman formal.
///
/// [method]: 'none' (tanpa bunga), 'flat' (bunga dihitung dari pokok awal),
/// atau 'annuity' (bunga efektif/anuitas, cicilan tetap).
/// [annualRate] dalam persen per tahun.
double calcInstallment({
  required double principal,
  required String method,
  required double annualRate,
  required int? tenor,
}) {
  if (tenor == null || tenor <= 0) return principal;
  switch (method) {
    case 'flat':
      return ((principal + principal * annualRate / 100 * tenor / 12) / tenor)
          .roundToDouble();
    case 'annuity':
      final i = annualRate / 1200;
      if (i == 0) return (principal / tenor).roundToDouble();
      final factor = 1 - pow(1 + i, -tenor);
      return (principal * i / factor).roundToDouble();
    default:
      return (principal / tenor).roundToDouble();
  }
}

/// Menambah [months] bulan; hari dijepit ke akhir bulan jika perlu
/// (31 Jan + 1 bulan = 28/29 Feb).
DateTime addMonthsClamped(DateTime from, int months) {
  final target = DateTime(from.year, from.month + months, 1);
  final lastDay = DateTime(target.year, target.month + 1, 0).day;
  return DateTime(target.year, target.month, from.day > lastDay ? lastDay : from.day);
}

/// Ringkasan angka satu utang/piutang.
class DebtSummary {
  final double principal;
  final double totalPayable;
  final double paid;
  final double installment;
  final int? tenor;

  const DebtSummary({
    required this.principal,
    required this.totalPayable,
    required this.paid,
    required this.installment,
    required this.tenor,
  });

  factory DebtSummary.compute({
    required double principal,
    required String method,
    required double rate,
    required int? tenor,
    required double paid,
  }) {
    final hasTenor = tenor != null && tenor > 0;
    final installment = hasTenor
        ? calcInstallment(
            principal: principal, method: method, annualRate: rate, tenor: tenor)
        : principal;
    final total = hasTenor ? installment * tenor! : principal;
    return DebtSummary(
      principal: principal,
      totalPayable: total,
      paid: paid,
      installment: installment,
      tenor: hasTenor ? tenor : null,
    );
  }

  double get remaining => max(0, totalPayable - paid);
  double get interestTotal => max(0, totalPayable - principal);
  double get progress =>
      totalPayable <= 0 ? 1 : (paid / totalPayable).clamp(0.0, 1.0).toDouble();
  bool get isSettled => remaining < 1;

  /// Jumlah cicilan yang sudah tertutup oleh total pembayaran.
  int get paidInstallments {
    if (tenor == null || installment <= 0) return 0;
    return min(tenor!, (paid / installment).floor());
  }

  /// Jatuh tempo cicilan berikutnya, atau null jika bukan cicilan / lunas.
  DateTime? nextDueDate(DateTime startDate) {
    if (tenor == null || isSettled) return null;
    final n = paidInstallments + 1;
    if (n > tenor!) return null;
    return addMonthsClamped(startDate, n);
  }
}
