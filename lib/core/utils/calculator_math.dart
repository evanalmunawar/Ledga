import 'dart:math';

import 'debt_math.dart' show addMonthsClamped;
import 'interest_math.dart';

/// Nilai investasi pada akhir satu tahun.
class ProjectionYear {
  final int year;
  final double invested;
  final double value;
  const ProjectionYear(this.year, this.invested, this.value);
}

class ProjectionResult {
  final double totalInvested;
  final double finalValue;
  final double gain;
  final double tax;
  final double realValue;
  final List<ProjectionYear> years;

  const ProjectionResult({
    required this.totalInvested,
    required this.finalValue,
    required this.gain,
    required this.tax,
    required this.realValue,
    required this.years,
  });

  double get netValue => finalValue - tax;
}

/// Proyeksi investasi dengan setoran bulanan.
///
/// [annualReturnPercent] diperlakukan sebagai imbal hasil efektif per tahun
/// (dimajemukkan bulanan setara), setoran masuk di akhir tiap bulan.
/// [taxOnGainPercent] memotong keuntungan di akhir; [inflationPercent]
/// dipakai untuk menghitung nilai riil (daya beli) di akhir.
ProjectionResult projectInvestment({
  required double initial,
  required double monthly,
  required double annualReturnPercent,
  required int years,
  double inflationPercent = 0,
  double taxOnGainPercent = 0,
}) {
  final monthlyRate = pow(1 + annualReturnPercent / 100, 1 / 12) - 1;
  var value = initial;
  var invested = initial;
  final rows = <ProjectionYear>[];

  for (var month = 1; month <= years * 12; month++) {
    value = value * (1 + monthlyRate) + monthly;
    invested += monthly;
    if (month % 12 == 0) rows.add(ProjectionYear(month ~/ 12, invested, value));
  }

  final gain = max(0.0, value - invested);
  final tax = gain * taxOnGainPercent / 100;
  final real = value / pow(1 + inflationPercent / 100, years);

  return ProjectionResult(
    totalInvested: invested,
    finalValue: value,
    gain: value - invested,
    tax: tax,
    realValue: real,
    years: rows,
  );
}

class SavingsResult {
  final double finalBalance;
  final double totalDeposits;
  final double grossInterest;
  final double tax;

  /// Bunga bersih yang sudah cair selama periode simulasi.
  final double netInterestPaid;

  /// Bunga yang sudah berjalan tapi belum cair di akhir simulasi (bersih).
  final double pendingInterest;

  const SavingsResult({
    required this.finalBalance,
    required this.totalDeposits,
    required this.grossInterest,
    required this.tax,
    required this.netInterestPaid,
    required this.pendingInterest,
  });
}

/// Simulasi tabungan/deposito dengan aturan yang sama seperti bunga otomatis
/// di aplikasi: bunga dihitung harian dari saldo awal hari, dibayar di akhir
/// periode ([frequency]: daily|monthly|yearly), pajak hanya dipotong pada
/// hari saat saldo di atas [taxFreeUpTo] (null = semua saldo).
///
/// [compound] true: bunga yang cair masuk saldo (berbunga lagi).
/// false: bunga ditarik (mis. deposito tanpa ARO), saldo pokok tetap.
/// Setoran bulanan masuk tiap tanggal yang sama dengan [start], mulai
/// satu bulan setelahnya.
SavingsResult simulateSavings({
  required double initial,
  required double monthly,
  required double ratePercent,
  required String frequency,
  required int months,
  required DateTime start,
  double taxPercent = 0,
  double? taxFreeUpTo,
  bool compound = true,
}) {
  final begin = dateOnly(start);
  final end = addMonthsClamped(begin, months);
  var balance = initial;
  var deposits = initial;
  var grossTotal = 0.0;
  var taxTotal = 0.0;
  var paid = 0.0;
  var pendingGross = 0.0;
  var pendingTax = 0.0;
  var boundary = nextInterestBoundary(begin, frequency);

  for (var d = begin; d.isBefore(end); d = DateTime(d.year, d.month, d.day + 1)) {
    if (balance > 0) {
      final gross = balance * ratePercent / 100 / 365;
      final taxed = taxPercent > 0 && (taxFreeUpTo == null || balance > taxFreeUpTo);
      pendingGross += gross;
      if (taxed) pendingTax += gross * taxPercent / 100;
    }

    final lastDay = DateTime(d.year, d.month + 1, 0).day;
    if (monthly > 0 && d != begin && d.day == min(begin.day, lastDay)) {
      balance += monthly;
      deposits += monthly;
    }

    final next = DateTime(d.year, d.month, d.day + 1);
    if (!next.isBefore(boundary)) {
      final net = pendingGross - pendingTax;
      grossTotal += pendingGross;
      taxTotal += pendingTax;
      paid += net;
      if (compound) balance += net;
      pendingGross = 0;
      pendingTax = 0;
      boundary = nextInterestBoundary(boundary, frequency);
    }
  }

  return SavingsResult(
    finalBalance: balance,
    totalDeposits: deposits,
    grossInterest: grossTotal,
    tax: taxTotal,
    netInterestPaid: paid,
    pendingInterest: pendingGross - pendingTax,
  );
}

/// Pajak final sederhana: [amount] x [ratePercent].
double flatTax(double amount, double ratePercent) =>
    max(0.0, amount) * ratePercent / 100;

/// Pajak bunga tabungan/deposito: baru dipotong jika saldo di atas batas.
double interestTax({
  required double grossInterest,
  required double ratePercent,
  double? balance,
  double taxFreeUpTo = 7500000,
}) {
  if (balance != null && balance <= taxFreeUpTo) return 0;
  return flatTax(grossInterest, ratePercent);
}
