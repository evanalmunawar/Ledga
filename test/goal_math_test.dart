import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/goal_math.dart';

void main() {
  test('progres dan sisa target', () {
    const p = GoalProgress(target: 1000000, saved: 250000);
    expect(p.remaining, 750000);
    expect(p.ratio, 0.25);
    expect(p.reached, false);
  });

  test('melebihi target tetap dibatasi 100% di progress bar', () {
    const p = GoalProgress(target: 1000000, saved: 1200000);
    expect(p.ratio, 1.0);
    expect(p.remaining, 0);
    expect(p.reached, true);
  });

  test('setoran per bulan sampai tenggat', () {
    final now = DateTime(2027, 1, 1);
    // 6 bulan lagi (181 hari / 30.4375 = 5.95 -> 6)
    expect(
      monthlyNeeded(remaining: 6000000, deadline: DateTime(2027, 7, 1), now: now),
      1000000,
    );
    // Tenggat kurang dari sebulan -> dihitung 1 bulan.
    expect(
      monthlyNeeded(remaining: 500000, deadline: DateTime(2027, 1, 10), now: now),
      500000,
    );
  });

  test('tanpa tenggat, tercapai, atau lewat tenggat -> null', () {
    final now = DateTime(2027, 1, 1);
    expect(monthlyNeeded(remaining: 1, deadline: null, now: now), null);
    expect(monthlyNeeded(remaining: 0, deadline: DateTime(2027, 6, 1), now: now), null);
    expect(monthlyNeeded(remaining: 1, deadline: DateTime(2026, 12, 1), now: now), null);
  });
}
