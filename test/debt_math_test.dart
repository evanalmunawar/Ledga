import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/debt_math.dart';

void main() {
  test('cicilan tanpa bunga', () {
    expect(
      calcInstallment(principal: 1200000, method: 'none', annualRate: 0, tenor: 12),
      100000,
    );
  });

  test('cicilan flat 12% setahun', () {
    // (12jt + 12jt * 12% * 1) / 12 = 1.12jt
    expect(
      calcInstallment(principal: 12000000, method: 'flat', annualRate: 12, tenor: 12),
      1120000,
    );
  });

  test('cicilan anuitas tanpa bunga sama dengan pokok dibagi tenor', () {
    expect(
      calcInstallment(principal: 1200000, method: 'annuity', annualRate: 0, tenor: 12),
      100000,
    );
  });

  test('cicilan anuitas 12% setahun, 12 bulan', () {
    final c = calcInstallment(
        principal: 12000000, method: 'annuity', annualRate: 12, tenor: 12);
    expect(c, closeTo(1066185, 1));
  });

  test('tanggal jatuh tempo dijepit akhir bulan', () {
    expect(addMonthsClamped(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
  });

  test('ringkasan: cicilan terbayar dan jatuh tempo berikutnya', () {
    final s = DebtSummary.compute(
      principal: 1200000,
      method: 'none',
      rate: 0,
      tenor: 12,
      paid: 250000,
    );
    expect(s.paidInstallments, 2);
    expect(s.remaining, 950000);
    expect(s.nextDueDate(DateTime(2027, 1, 15)), DateTime(2027, 4, 15));
  });

  test('utang pribadi tanpa tenor: sisa = pokok - terbayar', () {
    final s = DebtSummary.compute(
      principal: 500000, method: 'none', rate: 0, tenor: null, paid: 200000);
    expect(s.remaining, 300000);
    expect(s.isSettled, false);
  });
}
