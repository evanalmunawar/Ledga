import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/calculator_math.dart';

void main() {
  group('projectInvestment', () {
    test('tanpa imbal hasil: nilai akhir = modal + semua setoran', () {
      final r = projectInvestment(
          initial: 1000000, monthly: 500000, annualReturnPercent: 0, years: 2);
      expect(r.finalValue, closeTo(1000000 + 500000 * 24, 0.01));
      expect(r.totalInvested, 13000000);
      expect(r.years.length, 2);
    });

    test('imbal hasil 10% setahun tanpa setoran = modal x 1,1', () {
      final r = projectInvestment(
          initial: 1000000, monthly: 0, annualReturnPercent: 10, years: 1);
      expect(r.finalValue, closeTo(1100000, 0.01));
      expect(r.gain, closeTo(100000, 0.01));
    });

    test('pajak atas keuntungan dan nilai riil setelah inflasi', () {
      final r = projectInvestment(
        initial: 1000000,
        monthly: 0,
        annualReturnPercent: 10,
        years: 1,
        inflationPercent: 10,
        taxOnGainPercent: 10,
      );
      expect(r.tax, closeTo(10000, 0.01));
      expect(r.netValue, closeTo(1090000, 0.01));
      expect(r.realValue, closeTo(1000000, 0.01));
    });
  });

  group('simulateSavings', () {
    test('setahun, bunga ditarik, tanpa pajak: 3,65% dari 10 juta = 365 ribu', () {
      final r = simulateSavings(
        initial: 10000000,
        monthly: 0,
        ratePercent: 3.65,
        frequency: 'monthly',
        months: 12,
        start: DateTime(2027, 1, 1),
        compound: false,
      );
      // 12 bulan penuh dari 1 Jan = 365 hari -> pas 365.000 dan sudah cair semua.
      expect(r.grossInterest, closeTo(365000, 0.5));
      expect(r.netInterestPaid, closeTo(365000, 0.5));
      expect(r.finalBalance, 10000000);
      expect(r.pendingInterest, closeTo(0, 0.001));
    });

    test('bunga majemuk membuat saldo akhir lebih besar dari non-majemuk', () {
      SavingsResult run(bool compound) => simulateSavings(
            initial: 10000000,
            monthly: 0,
            ratePercent: 6,
            frequency: 'monthly',
            months: 12,
            start: DateTime(2027, 1, 1),
            compound: compound,
          );
      expect(run(true).finalBalance, greaterThan(run(false).finalBalance));
    });

    test('pajak hanya untuk saldo di atas batas bebas pajak', () {
      final below = simulateSavings(
        initial: 5000000,
        monthly: 0,
        ratePercent: 3.65,
        frequency: 'monthly',
        months: 1,
        start: DateTime(2027, 1, 1),
        taxPercent: 20,
        taxFreeUpTo: 7500000,
      );
      expect(below.tax, 0);
      final above = simulateSavings(
        initial: 10000000,
        monthly: 0,
        ratePercent: 3.65,
        frequency: 'monthly',
        months: 1,
        start: DateTime(2027, 1, 1),
        taxPercent: 20,
        taxFreeUpTo: 7500000,
      );
      expect(above.tax, closeTo(above.grossInterest * 0.2, 0.001));
    });

    test('setoran bulanan menambah total setoran', () {
      final r = simulateSavings(
        initial: 0,
        monthly: 1000000,
        ratePercent: 0,
        frequency: 'monthly',
        months: 6,
        start: DateTime(2027, 1, 15),
      );
      // Setoran tiap tanggal 15 mulai Februari sampai Juni (sebelum 15 Juli).
      expect(r.totalDeposits, 5000000);
    });
  });

  group('pajak', () {
    test('pajak final sederhana', () {
      expect(flatTax(100000000, 0.1), closeTo(100000, 0.001));
      expect(flatTax(-5, 10), 0);
    });

    test('pajak bunga tabungan bebas jika saldo <= 7,5 juta', () {
      expect(
          interestTax(grossInterest: 10000, ratePercent: 20, balance: 7500000), 0);
      expect(
          interestTax(grossInterest: 10000, ratePercent: 20, balance: 7500001), 2000);
      expect(interestTax(grossInterest: 10000, ratePercent: 20), 2000);
    });
  });
}
