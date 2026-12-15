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

  test('pembulatan per mata uang', () {
    expect(roundForCurrency(1234.567, 'IDR'), 1235);
    expect(roundForCurrency(1.2345, 'USD'), 1.23);
  });
}
