import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/interest_math.dart';

void main() {
  test('batas periode harian, bulanan, tahunan', () {
    final c = DateTime(2027, 3, 15);
    expect(nextInterestBoundary(c, 'daily'), DateTime(2027, 3, 16));
    expect(nextInterestBoundary(c, 'monthly'), DateTime(2027, 4, 1));
    expect(nextInterestBoundary(c, 'yearly'), DateTime(2028, 1, 1));
    expect(nextInterestBoundary(DateTime(2027, 12, 31), 'monthly'),
        DateTime(2028, 1, 1));
  });

  test('bunga sehari = saldo x bunga per tahun / 365', () {
    final v = interestForPeriod(
      start: DateTime(2027, 1, 1),
      end: DateTime(2027, 1, 2),
      ratePercent: 3.65,
      openingBalance: (_) => 1000000,
    );
    expect(v, closeTo(100, 0.0001));
  });

  test('bunga bulanan menjumlah tiap hari dengan saldo yang berubah', () {
    // Januari 2027: 31 hari; saldo 1 juta di 10 hari pertama, lalu 2 juta.
    final v = interestForPeriod(
      start: DateTime(2027, 1, 1),
      end: DateTime(2027, 2, 1),
      ratePercent: 3.65,
      openingBalance: (d) => d.day <= 10 ? 1000000 : 2000000,
    );
    expect(v, closeTo(10 * 100 + 21 * 200, 0.001));
  });

  test('saldo nol atau negatif tidak berbunga', () {
    final v = interestForPeriod(
      start: DateTime(2027, 1, 1),
      end: DateTime(2027, 1, 8),
      ratePercent: 5,
      openingBalance: (d) => d.day < 4 ? 0 : -100,
    );
    expect(v, 0);
  });

  test('pajak hanya dipotong dari hari saat saldo di atas batas', () {
    // Bunga 3.65%/thn -> Rp100/hari per 1 juta. Pajak 20%, bebas pajak <= 7,5 juta.
    // 3 hari saldo 5 juta (Rp500/hari, utuh) + 2 hari saldo 10 juta (Rp1.000/hari x 0,8).
    final v = netInterestForPeriod(
      start: DateTime(2027, 1, 1),
      end: DateTime(2027, 1, 6),
      ratePercent: 3.65,
      taxPercent: 20,
      taxFreeUpTo: 7500000,
      openingBalance: (d) => d.day <= 3 ? 5000000 : 10000000,
    );
    expect(v, closeTo(3 * 500 + 2 * 800, 0.001));
  });

  test('tanpa batas bebas pajak, semua bunga dipotong', () {
    final v = netInterestForPeriod(
      start: DateTime(2027, 1, 1),
      end: DateTime(2027, 1, 2),
      ratePercent: 3.65,
      taxPercent: 20,
      openingBalance: (_) => 1000000,
    );
    expect(v, closeTo(80, 0.0001));
  });

  test('pembulatan per mata uang', () {
    expect(roundForCurrency(1234.567, 'IDR'), 1235);
    expect(roundForCurrency(1.2345, 'USD'), 1.23);
  });
}
