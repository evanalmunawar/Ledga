import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/net_worth_math.dart';

void main() {
  test('satu bulan saja: titik harian', () {
    final s = [
      NetWorthPoint(DateTime(2027, 1, 1), 100),
      NetWorthPoint(DateTime(2027, 1, 2), 110),
    ];
    expect(netWorthChartPoints(s).length, 2);
  });

  test('lebih dari satu bulan: satu titik per bulan (terakhir)', () {
    final s = [
      NetWorthPoint(DateTime(2027, 1, 5), 100),
      NetWorthPoint(DateTime(2027, 1, 30), 120),
      NetWorthPoint(DateTime(2027, 2, 3), 130),
      NetWorthPoint(DateTime(2027, 2, 20), 150),
    ];
    final p = netWorthChartPoints(s);
    expect(p.map((e) => e.netWorth).toList(), [120, 150]);
  });

  test('dibatasi 12 bulan terakhir', () {
    final s = [
      for (var m = 1; m <= 15; m++) NetWorthPoint(DateTime(2027, m, 1), m * 10.0),
    ];
    final p = netWorthChartPoints(s);
    expect(p.length, 12);
    expect(p.first.netWorth, 40);
  });

  test('perubahan dan kunci hari', () {
    expect(netWorthChange([NetWorthPoint(DateTime(2027, 1, 1), 5)]), null);
    expect(
      netWorthChange([
        NetWorthPoint(DateTime(2027, 1, 1), 100),
        NetWorthPoint(DateTime(2027, 3, 1), 160),
      ]),
      60,
    );
    expect(dayKey(DateTime(2027, 3, 4)), '2027-03-04');
    expect(parseDayKey('2027-03-04'), DateTime(2027, 3, 4));
  });
}
